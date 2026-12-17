test_that("an app can be an object, a function or a URL", {
  skip_if_cannot_film()
  withr::defer(rm(sw_greet, envir = globalenv()))
  assign("sw_greet", function() "Hi", globalenv())
  server <- function(input, output) output$x <- shiny::renderText(sw_greet())
  environment(server) <- globalenv()
  app <- shiny::shinyApp(shiny::fluidPage(shiny::textOutput("x")), server)
  check <- \(app) {
    test_movie(app) |>
      expect_text("x", "Hi") |>
      pause(0.2) |>
      film(quiet = TRUE)
  }

  expect_no_error(check(app))
  expect_no_error(check(\() app))

  stage <- rlang::env(folder = withr::local_tempdir())
  url <- start_app(stage, app, NULL)
  withr::defer(stop_app(stage$app))
  expect_no_error(check(url))
  # It is not ours to stop.
  expect_true(stage$app$is_alive())
})

test_that("an app that does not start says why, and leaves no process behind", {
  skip_if_cannot_film()
  before <- child_processes()
  expect_error(
    test_movie(\() stop("No {way}")) |> pause() |> film(quiet = TRUE),
    "No {way}",
    fixed = TRUE
  )
  expect_error(
    test_movie("nowhere") |> pause() |> film(quiet = TRUE),
    "There is no app"
  )
  expect_equal(child_processes(), before)
})

test_that("the ffmpeg command also makes a video", {
  skip_if_cannot_film()
  skip_if(!nzchar(Sys.which("ffmpeg")), "No ffmpeg")
  local_mocked_bindings(find_encoder = \() encode_ffmpeg)
  path <- test_movie() |> pause(1) |> film(quiet = TRUE)
  expect_gt(file.size(path), 1000)
})
