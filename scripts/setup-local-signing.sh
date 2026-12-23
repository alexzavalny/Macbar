#!/bin/zsh
# Creates a self-signed code-signing certificate in your login keychain, so rebuilds keep the
# same signature and macOS privacy grants (Accessibility, Screen Recording, Calendar, Automation)
# survive. Run once per Mac. The key never leaves the keychain and is not written to the repo;
# scripts/local-signing.env (gitignored) records only the certificate's name.
set -euo pipefail
cd "${0:A:h:h}"
name="Macbar Local Signing"
keychain="$HOME/Library/Keychains/login.keychain-db"

if ! security find-certificate -c "$name" "$keychain" >/dev/null 2>&1; then
  work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
  pass="$(/usr/bin/openssl rand -hex 12)"
  /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=$name" \
    -keyout "$work/key.pem" -out "$work/cert.pem" \
    -addext "keyUsage=critical,digitalSignature" -addext "extendedKeyUsage=critical,codeSigning" 2>/dev/null
  /usr/bin/openssl pkcs12 -export -inkey "$work/key.pem" -in "$work/cert.pem" -out "$work/id.p12" -passout "pass:$pass"
  security import "$work/id.p12" -k "$keychain" -P "$pass" -T /usr/bin/codesign
  # Trusting a code-signing certificate asks for your login password once.
  security add-trusted-cert -r trustRoot -p codeSign -k "$keychain" "$work/cert.pem"
fi

print "MACBAR_SIGN_IDENTITY=\"$name\"" > scripts/local-signing.env
security find-identity -v -p codesigning | grep "$name" || { print -u2 "Certificate is not trusted yet."; exit 1; }
print "Done. scripts/run.sh will now sign with \"$name\"."
