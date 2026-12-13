import gleam/bit_array
import gleam/crypto
import gleam/http/request
import gleam/list
import gleam/result
import gleam/string
import wisp.{type Request}

// for the love of god i do not want to store your actual ip address
pub fn hash(request: Request) -> String {
  let ip =
    request.get_header(request, "x-forwarded-for")
    |> result.map(fn(header) {
      string.split(header, ",") |> list.last |> result.unwrap("")
    })
    |> result.unwrap("")
    |> string.trim

  crypto.hmac(<<ip:utf8>>, crypto.Sha256, <<
    wisp.get_secret_key_base(request):utf8,
  >>)
  |> bit_array.base16_encode
}
