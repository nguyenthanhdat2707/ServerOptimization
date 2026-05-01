FROM postgres:15-alpine

COPY postgresql.conf /etc/postgresql/postgresql.conf

ENV POSTGRES_PASSWORD=testpassword
ENV PGDATA=/var/lib/postgresql/data

CMD ["postgres", "-c", "config_file=/etc/postgresql/postgresql.conf"]
