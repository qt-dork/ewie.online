-- name: InsertPost :exec
insert into posts (path, title)
values (?, ?)
on conflict (path) do update set title = excluded.title
