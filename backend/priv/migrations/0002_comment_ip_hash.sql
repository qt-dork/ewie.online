-- add a ip address hash on comments

alter table comments add column ip_hash text;

create index comments_by_ip_hash on comments (ip_hash, created_at);
