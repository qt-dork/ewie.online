-- name: ApprovedCommentCount :one
select
    posts.path,
    count(comments.id) as approved_comments
from posts
left join comments
    on comments.post_id = posts.id
    and comments.status = 'approved'
where posts.path = ?
group by posts.id;

-- name: InsertComment :one
insert into comments (
    post_id, parent_id, status, author_name, avatar_preset, avatar_shape,
    favorite_color, author_website, body_markdown, visitor_id, ip_hash, created_at
)
values (
    (select id from posts where path = ?), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
)
returning id;

-- name: PostPaths :many
select path from posts;

-- name: CommentsFromVisitor :one
-- just used for migration stuff
SELECT count(*) AS comments FROM comments WHERE visitor_id = ?;

-- name: RecentCommentsFromIp :one
select count(*) as comments from comments where ip_hash = ? and created_at > ?;

-- name: ThreadComments :many
-- Only shows approved comments, and tombstones for deleted comments.
-- And pending comments from you.
select
    comments.id,
    comments.parent_id,
    comments.status,
    comments.author_name,
    comments.author_website,
    comments.avatar_preset,
    comments.avatar_shape,
    comments.favorite_color,
    comments.body_markdown,
    comments.created_at
from comments
join posts on posts.id = comments.post_id
where posts.path = ?
    and (
        comments.status in ('approved', 'deleted')
        or (comments.status = 'pending' and comments.visitor_id = ?)
    )
order by comments.created_at, comments.id;

-- name: PostId :one
select id from posts where path = ?;

-- name: ReplyableComment :one
select comments.id
from comments
join posts on posts.id = comments.post_id
where comments.id = ?
    and posts.path = ?
    and comments.status = 'approved';

-- name: ReplyTarget :one
-- For inline reply form
select posts.path
from comments
join posts on posts.id = comments.post_id
where comments.id = ?
    and comments.status = 'approved';

-- name: VisitorLastComment :one
-- Non-logged-in account's data to autofill
select author_name, avatar_preset, avatar_shape, favorite_color
from comments
where visitor_id = ?
    and author_name is not null
    and avatar_preset is not null
    and avatar_shape is not null
    and favorite_color is not null
order by created_at desc
limit 1;

-- name: PendingComments :many
-- Moderation queue
select
    comments.id,
    comments.parent_id,
    comments.status,
    comments.author_name,
    comments.author_website,
    comments.avatar_preset,
    comments.avatar_shape,
    comments.favorite_color,
    comments.body_markdown,
    comments.created_at,
    posts.path as post_path,
    posts.title as post_title,
    parents.author_name as parent_author_name
from comments
join posts on posts.id = comments.post_id
left join comments as parents on parents.id = comments.parent_id
where comments.status = 'pending'
order by comments.created_at, comments.id;

-- name: PendingCommentCount :one
select count(*) as waiting from comments where status = 'pending';

-- name: ApproveComment :exec
update comments set status = 'approved' where id = ? and status = 'pending';

-- name: DeleteComment :exec
-- soft delete not hard delete
update comments set status = 'deleted' where id = ?;
