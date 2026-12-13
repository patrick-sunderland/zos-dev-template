#!/bin/sh
export PATH="$HOME/.pyenv/shims:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
#
# run: chmod +x zosup.sh
# to make executable, then run: ./zosup.sh <file_path> [TARGET.PDS]
if [ -z "$1" ]; then
  echo "Usage: ./zosup.sh <file_path> [TARGET.PDS]"
  exit 1
fi

FILE="$1"
PDS="${2:-IBMUSER.JCL}"

if [ -z "$ZOS_PASS" ]; then
  printf "Enter z/OS password for IBMUSER: "
  stty -echo
  read ZOS_PASS
  stty echo
  printf "\n"
fi

export ZOS_PASS FILE PDS

python3 - << 'EOF'
import os, ssl
from ftplib import FTP_TLS

host = "192.168.2.150"
user = "IBMUSER"
passwd = os.environ["ZOS_PASS"]
local_file = os.environ["FILE"]
pds = os.environ["PDS"].upper()
member = os.path.splitext(os.path.basename(local_file))[0].upper()

ctx = ssl.create_default_context()
ctx.check_hostname = False
ctx.verify_mode = ssl.CERT_NONE
ctx.set_ciphers("DEFAULT:@SECLEVEL=0")

ftps = FTP_TLS(context=ctx)
ftps.connect(host, 21)
ftps.login(user, passwd)
ftps.prot_p()

ftps.sendcmd("SITE ISPFSTATS SBDATACONN=(IBM-1047,ISO8859-1)")

with open(local_file, "rb") as f:
    resp = ftps.storlines(f"STOR '{pds}({member})'", f)

print(resp)
ftps.quit()
EOF

