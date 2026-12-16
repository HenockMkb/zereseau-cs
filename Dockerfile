# syntax=docker/dockerfile:1
FROM php:8.3-apache

# msmtp fournit la commande d'envoi utilisée par mail()
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends msmtp ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && mv "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini" \
    && echo 'sendmail_path = "/usr/bin/msmtp -t -i"' > "$PHP_INI_DIR/conf.d/mail.ini"

COPY . /var/www/html/

# Génère /etc/msmtprc au démarrage : les identifiants SMTP ne sont jamais dans l'image
COPY --chmod=755 <<"EOF" /usr/local/bin/entrypoint.sh
#!/bin/sh
set -e

if [ -n "$SMTP_HOST" ]; then
    SMTP_PORT="${SMTP_PORT:-587}"
    # 465 = TLS direct, les autres ports = STARTTLS
    if [ "$SMTP_PORT" = "465" ]; then STARTTLS=off; else STARTTLS=on; fi

    cat > /etc/msmtprc <<CONF
account default
host $SMTP_HOST
port $SMTP_PORT
auth on
user $SMTP_USER
password "$SMTP_PASSWORD"
from ${SMTP_FROM:-$SMTP_USER}
tls on
tls_starttls $STARTTLS
tls_trust_file /etc/ssl/certs/ca-certificates.crt
timeout 30
CONF
    chown root:www-data /etc/msmtprc
    chmod 640 /etc/msmtprc
else
    echo "SMTP_HOST non défini : les inscriptions ne pourront pas envoyer d'emails" >&2
fi

exec docker-php-entrypoint "$@"
EOF

EXPOSE 80
ENTRYPOINT ["entrypoint.sh"]
CMD ["apache2-foreground"]
