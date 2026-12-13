import wisp.{type Request, type Response}

pub fn apply(request: Request, handler: fn(Request) -> Response) -> Response {
  let request = wisp.method_override(request)
  use <- wisp.log_request(request)
  use <- wisp.rescue_crashes
  use request <- wisp.handle_head(request)
  handler(request)
}
