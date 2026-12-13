#!/bin/sh
cat << 'EOF' > zosup.sh
#!/bin/sh
if [ -z "$1" ]; then
  echo "Usage: ./zosup.sh <file_path> [TARGET.PDS]"
  exit 1
fi

FILE="$1"
PDS="${2:-IBMUSER.JCL}"
FILENAME=$(basename "$FILE")
MEMBER=$(echo "${FILENAME%.*}" | tr '[:lower:]' '[:upper:]')

curl --ftp-ssl -k --use-ascii -u IBMUSER \
  --quote "SITE ISPFSTATS SITE SBDATACONN=(IBM-1047,ISO8859-1)" \
  -T "$FILE" \
  "ftp://192.168.2.150/'${PDS}(${MEMBER})'"
EOF

cat << 'EOF' > zossub.sh
#!/bin/sh
if [ -z "$1" ]; then
  echo "Usage: ./zossub.sh <jcl_file>"
  exit 1
fi

FILE="$1"
FILENAME=$(basename "$FILE")
BASENAME=$(echo "${FILENAME%.*}" | tr '[:lower:]' '[:upper:]')

curl --ftp-ssl -k --use-ascii -u IBMUSER \
  --quote "SITE FILETYPE=JES SITE SBDATACONN=(IBM-1047,ISO8859-1)" \
  -T "$FILE" \
  "ftp://192.168.2.150/'IBMUSER.${BASENAME}'"
EOF

chmod +x ./zosup.sh ./zossub.sh
