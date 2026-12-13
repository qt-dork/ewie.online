import ewie/comment/handler as comment_handler
import ewie/context.{type Context}
import ewie/dashboard/handler as dashboard_handler
import ewie/middleware
import gleam/http
import wisp.{type Request, type Response}

pub fn handle_request(request: Request, context: Context) -> Response {
  use request <- middleware.apply(request)
  case wisp.path_segments(request) {
    ["health"] -> wisp.ok()
    ["comment-counts"] -> comment_handler.counts(request, context)
    ["posts", ..] ->
      case comment_handler.post_path(request) {
        Ok(path) ->
          case request.method {
            http.Post -> comment_handler.submit(request, context, path)
            _ -> comment_handler.thread(request, context, path)
          }
        Error(Nil) -> wisp.not_found()
      }
    ["comments", "new"] -> comment_handler.reply_form(request, context)
    ["dashboard", "login"] -> dashboard_handler.log_in(request, context)
    ["dashboard", "logout"] -> dashboard_handler.log_out(request, context)
    ["dashboard", "menu"] -> dashboard_handler.menu(request, context)
    ["dashboard", "queue"] -> dashboard_handler.queue(request, context)
    ["dashboard", "comments", id, "approve"] ->
      dashboard_handler.approve(request, context, id)
    ["admin", "comments", id, "delete"] ->
      dashboard_handler.delete(request, context, id)
    _ -> wisp.not_found()
  }
}
