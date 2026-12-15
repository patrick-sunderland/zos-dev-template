//PSCRTRNW JOB (ACCT),'RENEW CERTS',CLASS=A,MSGCLASS=H,
//              REGION=0M,NOTIFY=&SYSUID
//*===================================================================*
//* JOB: PSCRTRNW                                                     *
//* PURPOSE: DYNAMICALLY COMPUTE NOTBEFORE (TODAY - 2 DAYS) AND       *
//*          NOTAFTER (TODAY + 363 DAYS) IN REXX AND REPLACE/RENEW    *
//*          ALL SERVER CERTIFICATES ON VS01 WITH 365-DAY             *
//*          (CHROME/ZOWE COMPLIANT) CERTIFICATES SIGNED BY VSICA     *
//*          CONTAINING IP(192.168.2.150) AND DOMAIN('vs01') SANS.    *
//*                                                                   *
//* CERTIFICATES IMPACTED:                                            *
//*                                                                   *
//* DBGMGR, Db2, TN3270, FTPS (AT-TLS)                                *
//*   - AFTER RUN: F PAGENT,UPDATE                                    *
//*                                                                   *
//* CICS                                                              *
//*    - AFTER RUN: F CICSTS61,CEMT PERFORM SSL REBUILD               *
//*                                                                   *
//* IZUSVR1, ZOSCSRV, CSQ9WEB, EQAPROF (LIBERTY JAVA SERVERS)         *
//*   - AFTER RUN: F IZUSVR1,REFRESH,KEYSTORE                         *
//*                F ZOSCSRV,REFRESH,KEYSTORE                         *
//*                F CSQ9WEB,REFRESH,KEYSTORE                         *
//*                C EQAPROF                                          *
//*                  (WAIT FOR IT TO END, THEN:)                      *
//*                S EQAPROF                                          *
//*                                                                   *
//* RSED, RSEAPI (JAVA/USS DAEMONS THAT READ RSEDRING AT STARTUP)     *
//*   - AFTER RUN: P RSED                                             *
//*                P RSEAPI                                           *
//*                P RSEAPI1                                          *
//*                (WAIT FOR THEM TO END, THEN:)                      *
//*                S RSED                                             *
//*                S RSEAPI                                           *
//*                                                                   *
//* EQARMTD (JAVA/USS REMOTE DEBUG SERVICE - /etc/debug/keystore.p12) *
//*   - AFTER RUN: P EQARMTD                                          *
//*                (WAIT FOR IT TO END, THEN:)                        *
//*                S EQARMTD                                          *
//*===================================================================*
//* NOTE: STEP1 below has 'EXEC PGM=IEBGENERx' to force JCL a ERROR,  *
//* replace with 'EXEC PGM=IEBGENER' to actually run the job!         *
//STEP1    EXEC PGM=IEBGENERx
//SYSPRINT DD   DUMMY
//SYSIN    DD   DUMMY

//SYSUT2   DD   DSN=&&REXX(RENEWCRT),DISP=(,PASS),UNIT=SYSALLDA,
//             SPACE=(TRK,(2,1,1)),DCB=(RECFM=FB,LRECL=80,BLKSIZE=3120)
//SYSUT1   DD   DATA,DLM=$$
/* REXX - Dynamically compute NotBefore (Today-2) & NotAfter (+363) */
base_today = DATE('B')
nb_s = DATE('S', base_today - 2, 'B')
na_s = DATE('S', base_today + 363, 'B')
nb = LEFT(nb_s,4) || '-' || SUBSTR(nb_s,5,2) || '-' || RIGHT(nb_s,2)
na = LEFT(na_s,4) || '-' || SUBSTR(na_s,5,2) || '-' || RIGHT(na_s,2)
SAY 'Computed Certificate Validity: NOTBEFORE=' nb ' NOTAFTER=' na
/* 1. IZUSVR - VS01zOSMFCert (ZOSMF_RING & IZUKeyring.IZUDFLT) */
CALL RenewCert 'IZUSVR', 'VS01zOSMFCert', 'ZOSMF_CERT', 'CA', ,
               'ZOSMF_RING IZUKeyring.IZUDFLT', nb, na
/* 2. ZOSCSRV - ZOSCONN (ZCONNECT) */
CALL RenewCert 'ZOSCSRV', 'ZOSCONN', 'IBM z/OS Connect', 'CA', ,
               'ZCONNECT', nb, na
/* 3. STCRSE - ZOSEXPL (RSEDRING) */
CALL RenewCert 'STCRSE', 'ZOSEXPL', 'IBM z/OS Explorer', 'US', ,
               'RSEDRING', nb, na
/* 4. STCDBG - EQAPROF (EQAPROF_Ring) */
CALL RenewCert 'STCDBG', 'EQAPROF', 'IBM z/OS Debugger', 'US', ,
               'EQAPROF_Ring', nb, na
/* 5. STCDBG - DBGMGR (DBGRING) */
CALL RenewCert 'STCDBG', 'DBGMGR', 'IBM z/OS Debug Mgr', 'US', ,
               'DBGRING', nb, na
/* 6. CICSUSER - CICS_Server (CICSRNG) */
CALL RenewCert 'CICSUSER', 'CICS_Server', 'CICS_CERT', 'CA', ,
               'CICSRNG', nb, na
/* 7. STCDB2 - DB2MSTR (DB2RING) */
CALL RenewCert 'STCDB2', 'DB2MSTR', 'IBM DB2', 'US', ,
               'DB2RING', nb, na
/* 8. SYSTEM - VS01TelnetCert (TELNET_RING) */
CALL RenewCert 'SYSTEM', 'VS01TelnetCert', 'TN3270_CERT', 'CA', ,
               'TELNET_RING', nb, na
/* 9. SYSTEM - VS01FTPSCert (FTPS_RING) */
CALL RenewCert 'SYSTEM', 'VS01FTPSCert', 'FTPS_CERT', 'CA', ,
               'FTPS_RING', nb, na
/* 10. STCMQ - MQWEBCERT (MQWEBRING) */
CALL RenewCert 'STCMQ', 'MQWEBCERT', 'IBM MQ Web', 'US', ,
               'MQWEBRING', nb, na
/* 11. STCDBG - EQARMTD (EQARMTD_Ring -> /etc/debug/keystore.p12) */
"RACDCERT ID(STCDBG) ADDRING(EQARMTD_Ring)"
"RACDCERT ID(STCDBG) CONNECT(CERTAUTH LABEL('VSICA')" ,
  "RING(EQARMTD_Ring) USAGE(CERTAUTH))"
CALL RenewCert 'STCDBG', 'EQARMTD', 'IBM Remote Debug', 'US', ,
               'EQARMTD_Ring', nb, na
"DELETE 'IBMUSER.EQARMTD.P12'"
"RACDCERT ID(STCDBG) EXPORT(LABEL('EQARMTD'))" ,
  "DSN('IBMUSER.EQARMTD.P12')" ,
  "FORMAT(PKCS12DER) PASSWORD('ibmuser')"
"OPUT 'IBMUSER.EQARMTD.P12' '/etc/debug/keystore.p12' BINARY"
"DELETE 'IBMUSER.EQARMTD.P12'"
CALL BPXWUNIX "chown STCDBG:SYS1 /etc/debug/keystore.p12 &&" ,
              "chmod 640 /etc/debug/keystore.p12"
"SETROPTS RACLIST(DIGTCERT DIGTRING) REFRESH"
EXIT RC
RenewCert: PROCEDURE
  PARSE ARG uid, lbl, ou, country, rings, nb, na
  SAY '------------------------------------------------------------'
  SAY 'Renewing' lbl 'for' uid '(' nb 'to' na ')'
  DO i = 1 TO WORDS(rings)
    rng = WORD(rings, i)
    "RACDCERT ID("uid") REMOVE(ID("uid") LABEL('"lbl"') RING("rng"))"
  END
  "RACDCERT ID("uid") DELETE(LABEL('"lbl"'))"
  "RACDCERT ID("uid") GENCERT" ,
    "SUBJECTSDN(CN('192.168.2.150') OU('"ou"') O('IBM') C('"country"'))" ,
    "NOTBEFORE(DATE("nb")) NOTAFTER(DATE("na"))" ,
    "ALTNAME(IP(192.168.2.150) DOMAIN('vs01'))" ,
    "WITHLABEL('"lbl"') SIGNWITH(CERTAUTH LABEL('VSICA'))" ,
    "KEYUSAGE(HANDSHAKE DATAENCRYPT DOCSIGN)"
  DO i = 1 TO WORDS(rings)
    rng = WORD(rings, i)
    "RACDCERT ID("uid") CONNECT(ID("uid") LABEL('"lbl"')" ,
      "RING("rng") DEFAULT USAGE(PERSONAL))"
  END
  RETURN
$$
//*
//STEP2    EXEC PGM=IKJEFT01
//SYSEXEC  DD   DSN=&&REXX,DISP=(OLD,DELETE)
//SYSTSPRT DD   SYSOUT=*
//SYSTSIN  DD   *
%RENEWCRT
/*
