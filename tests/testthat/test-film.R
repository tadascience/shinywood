# Before it is mocked.
real_close <- close_stage

test_that("steps do in the app what a user would do", {
  skip_if_cannot_film()
  before <- child_processes()

  disc <- at_js(
    "(() => {
      const box = document.getElementById(id).getBoundingClientRect();
      return [box.x + 1 + disc.x, box.y + 1 + disc.y]; // With the border
    })()",
    id = "canvas"
  )
  demo <- test_movie(language = "pt-BR") |>
    say("Hello") |>
    click("name") |>
    type("Zoé's +1", replace = TRUE) |>
    press("Shift+Tab") |>
    expect_text("name", "Zoé's +1") |>
    click("fruit") |>
    click(".selectize-dropdown [data-value=Fig]") |>
    drag("size", by = c(40, 0)) |>
    expect_js("Number(document.getElementById('size').value) > 50") |>
    drag(disc, by = c(100, 20)) |>
    expect_js("Math.abs(disc.x - 140) < 2 && Math.abs(disc.y - 60) < 2") |>
    double_click("canvas") |>
    expect_text("said", "Zoé's +1, Fig, ") |>
    expect_text("said", "TRUE, pt_BR, pt-BR") |>
    expect_js("keys.includes('Shift+Tab') && keys.includes('Z')") |>
    click("slow") |>
    expect_js("document.getElementById('slept').innerText === 'Done'") |>
    click("far") |>
    expect_text("reached", "Far away") |>
    run_js("document.title = title", title = "The end") |>
    expect_js("document.title === 'The end'") |>
    pause(1)

  expect_message(path <- film(demo), "Filmed")
  expect_equal(path, demo$path)
  expect_true(all(file.exists(path, sub("mp4$", "jpg", path))))
  expect_equal(child_processes(), before)

  skip_if_not_installed("av")
  video <- av::av_media_info(path)
  expect_equal(c(video$video$width, video$video$height), c(400, 300))
  expect_gt(video$duration, 5)
})

test_that("the view zooms, also in a page that is scrolled, and the app does not know", {
  skip_if_cannot_film()
  skip_if_not_installed("jpeg")
  # Is the color of the button in the middle of the last image?
  images <- new.env()
  local_mocked_bindings(close_stage = \(stage) {
    images$last <- jpeg::readJPEG(image_path(stage, stage$images))
    images$view <- stage$view
    real_close(stage)
  })
  test_movie() |>
    run_js("document.getElementById('canvas').style.width = '500px'") |>
    zoom_in("canvas") |>
    film(quiet = TRUE)
  # With its border, the canvas takes 80% of the width.
  expect_equal(images$view$zoom, 0.8 * 800 / 502, tolerance = 0.01)

  test_movie() |>
    run_js("window.resized = 0; addEventListener('resize', () => resized++)") |>
    run_js(
      "document.getElementById('far').style.cssText = 'background: #f00; color: #f00'"
    ) |>
    zoom_in("far", zoom = 4) |>
    expect_js("window.scrollY > 500 && resized === 0") |>
    pause(0.2) |>
    film(quiet = TRUE)

  expect_equal(images$view$zoom, 4)
  size <- dim(images$last)
  expect_equal(size[1:2], c(300, 400))
  # About 5% of the image, and 0.3% without zoom.
  red <- images$last[,, 1] > 0.8 & images$last[,, 2] < 0.2
  expect_gt(mean(red), 0.03)
})
