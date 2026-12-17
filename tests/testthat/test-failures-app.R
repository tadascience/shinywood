film_error <- function(movie) {
  error <- expect_error(
    film(movie, quiet = TRUE),
    class = "shinywood_step_error"
  )
  cli::ansi_strip(conditionMessage(error))
}

test_that("problems of the app fail", {
  skip_if_cannot_film()
  expect_match(
    film_error(test_movie() |> click("error")),
    "\"failing\" shows an error: It {broke}",
    fixed = TRUE
  )
  stopped <- film_error(test_movie() |> click("stop"))
  expect_match(stopped, "The app stopped")
  expect_match(stopped, "Bye")
  expect_match(
    film_error(test_movie() |> click("dialog")),
    "dialog of the browser"
  )
})

test_that("checks fail with what they found", {
  skip_if_cannot_film()
  expect_match(
    film_error(test_movie() |> expect_text("said", "Somebody")),
    "Nobody, Apple"
  )
  expect_match(film_error(test_movie() |> expect_js("1 + 1")), "`2`")
  expect_match(film_error(test_movie() |> type("a")), "no field to type into")
})
