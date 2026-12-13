create table login_failures (
    ip_hash text not null,
    failed_at integer not null
) strict;

create index login_failures_by_ip on login_failures (ip_hash, failed_at);
