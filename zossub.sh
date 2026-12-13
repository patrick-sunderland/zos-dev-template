#!/bin/sh
export PATH="$HOME/.pyenv/shims:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
#
# run: chmod +x zossub.sh to make this .sh file executable, then run: 
#    ./zossub.sh <jcl_file>        <to submit a JCL file to JES.>
# Or run:
#    ./zossub.sh <jcl_file> --wait  <to submit a JCL file to JES and optionally wait for
#                                   completion downloading the job logs to local file.>
#
if [ -z "$1" ]; then
  echo "Usage: ./zossub.sh <jcl_file> [-w|wait]"
  exit 1
fi

FILE="$1"
WAIT_FLAG="$2"

if [ -z "$ZOS_PASS" ]; then
  printf "Enter z/OS password for IBMUSER: "
  stty -echo
  read ZOS_PASS
  stty echo
  printf "\n"
fi

export ZOS_PASS FILE WAIT_FLAG

python3 - << 'EOF'
import os, re, ssl, time
from ftplib import FTP_TLS

host = "192.168.2.150"
user = "IBMUSER"
passwd = os.environ["ZOS_PASS"]
jcl_file = os.environ["FILE"]
wait_flag = os.environ.get("WAIT_FLAG", "")
job_name = os.path.splitext(os.path.basename(jcl_file))[0].upper()

ctx = ssl.create_default_context()
ctx.check_hostname = False
ctx.verify_mode = ssl.CERT_NONE
ctx.set_ciphers("DEFAULT:@SECLEVEL=0")

ftps = FTP_TLS(context=ctx)
ftps.connect(host, 21)
ftps.login(user, passwd)
ftps.prot_p()

ftps.sendcmd("SITE FILETYPE=JES JESOWNER=* JESJOBNAME=* JESSTATUS=ALL SBDATACONN=(IBM-1047,ISO8859-1)")

print(f"Submitting {jcl_file} to JES...")
with open(jcl_file, "rb") as f:
    resp = ftps.storlines(f"STOR {job_name}.JCL", f)

print(resp)
match = re.search(r"JOB\d{5}", resp)
if not match:
    print("Could not parse JOBID from JES response.")
    ftps.quit()
    exit(1)

jobid = match.group(0)
print(f"Submitted successfully: {jobid}")

if wait_flag not in ("-w", "--wait", "wait"):
    ftps.quit()
    exit(0)

# Poll until job reaches OUTPUT
status = ""
for attempt in range(1, 31):
    time.sleep(2)
    lines = []
    ftps.retrlines("LIST", lines.append)
    job_lines = [l for l in lines if jobid in l]
    if job_lines:
        parts = job_lines[0].split()
        status = parts[3] if len(parts) > 3 else ""
        print(f"Polling {jobid} ({attempt}): {job_lines[0]}")
        if status == "OUTPUT":
            break
    else:
        print(f"Polling {jobid} ({attempt}): Waiting in queue...")

if status != "OUTPUT":
    print(f"Timed out waiting for {jobid} to finish.")
    ftps.quit()
    exit(1)

out_file = f"{job_name}_{jobid}.out"
spool_lines = []
ftps.retrlines(f"RETR {jobid}.x", spool_lines.append)
ftps.quit()

with open(out_file, "w") as out:
    out.write("\n".join(spool_lines) + "\n")

print(f"Spool output saved to: {out_file}")
print("-" * 40)
for line in spool_lines:
    if any(k in line for k in ("IEF142I", "IEF450I", "COND CODE", "ABEND", "RC=")):
        print(line)
EOF
