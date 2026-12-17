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
