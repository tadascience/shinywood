skip_if_cannot_film <- function() {
  skip_on_cran()
  skip_if(is.null(suppressMessages(chromote::find_chrome())), "No Chrome")
  skip_if(!is_installed_encoder(), "No encoder")
}

is_installed_encoder <- function() {
  rlang::is_installed("av") || nzchar(Sys.which("ffmpeg"))
}

# A small and quick movie, in a folder that the test removes.
test_movie <- function(
  app = test_path("app"),
  ...,
  timeout = 2,
  env = parent.frame()
) {
  folder <- withr::local_tempdir(.local_envir = env)
  movie(
    app,
    file.path(folder, "test.mp4"),
    width = 800,
    height = 600,
    scale = 0.5,
    fps = 5,
    timeout = timeout,
    ...
  )
}

# The processes that this one started. The supervisor of processx stays for the next
# ones, until R ends.
child_processes <- function() {
  children <- ps::ps_children(ps::ps_handle(), recursive = TRUE)
  names <- vapply(children, \(x) tryCatch(ps::ps_name(x), error = \(e) ""), "")
  sort(names[!grepl("supervisor", names) & nzchar(names)])
}
