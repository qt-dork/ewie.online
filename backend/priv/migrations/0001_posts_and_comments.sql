-- Just a mirror of the lume posts
create table posts (
  id integer primary key,
  path text not null unique,
  title text not null
) strict;

create table comments (
  id integer primary key,
  post_id integer not null references posts (id),
  parent_id integer references comments (id),
  status text not null check (status in ('pending', 'approved', 'deleted')),
  author_name text,
  avatar_preset text,
  avatar_shape text,
  favorite_color text check (
    favorite_color glob '#[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]'
  ),
  body_markdown text not null,
  visitor_id text not null,
  created_at integer not null
) strict;

create index comments_by_post_and_status on comments (post_id, status);
