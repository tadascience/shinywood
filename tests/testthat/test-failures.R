film_error <- function(movie) {
  error <- expect_error(
    film(movie, quiet = TRUE),
    class = "shinywood_step_error"
  )
  expect_false(file.exists(movie$path))
  message <- cli::ansi_strip(conditionMessage(error))
  # The folder is another one each time.
  gsub("'[^']*test-failed.jpg'", "'test-failed.jpg'", message)
}

test_that("a failing step is named, and leaves no process behind", {
  skip_if_cannot_film()
  before <- child_processes()

  demo <- test_movie() |> pause(0.2) |> click("#nothing")
  expect_snapshot(cat(film_error(demo)))
  expect_true(file.exists(sub("\\.mp4$", "-failed.jpg", demo$path)))
  expect_equal(child_processes(), before)
})

test_that("what cannot be clicked on fails", {
  skip_if_cannot_film()
  expect_snapshot({
    cat(film_error(test_movie() |> click("under")))
    cat(film_error(test_movie() |> click("invisible")))
    cat(film_error(test_movie() |> click(c(900, 10))))
  })
})
