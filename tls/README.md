# TLS certificate for the HTTPS setup

Put your certificate and key here, for the DNS name in `CASEPACK_HOSTNAME`:

- `fullchain.pem`: the certificate followed by its intermediate certificates;
- `privkey.pem`: its private key (unencrypted PEM). `chmod 600` is fine: the `tls-certs` helper
  copies both into a volume the TLS front can read.

They aren't committed (`.gitignore`). After renewing them, run
`docker compose -f docker-compose.yml -f docker-compose.https.yml run --rm tls-certs` and
`... restart tls-front`.
