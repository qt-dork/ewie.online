-- name: RecordLoginFailure :exec
insert into login_failures (ip_hash, failed_at) values (?, ?);

-- name: RecentLoginFailures :one
select count(*) as failures from login_failures where ip_hash = ? and failed_at > ?
