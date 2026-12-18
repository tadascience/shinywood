# shinywood <img src="man/figures/logo.svg" align="right" height="139" alt="" />

<!-- badges: start -->
[![Lifecycle: experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![R-CMD-check](https://github.com/tadascience/shinywood/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/tadascience/shinywood/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

Film demos of Shiny apps from a script.

A demo video is out of date as soon as the app changes. With shinywood, it is an R
script: a scenario that is played in the real app, in a Chrome without a window. When
the app changes, run the script again. If a step fails, so does the script: no video is
better than a wrong one.

## Installation

```r
# install.packages("pak")
pak::pak("tadascience/shinywood")
```

It needs [Chrome](https://www.google.com/chrome/), and something to make videos:
the av package (`pak::pak("av")`), or the `ffmpeg` command.

## Film an app

This films one of the example apps of shiny:

```r
library(shinywood)

app <- system.file("examples-shiny", "03_reactivity", package = "shiny")

movie(app, "reactivity.mp4") |>
  say("The page follows what you choose", seconds = 2) |>
  click("dataset") |>
  click("[data-value=cars]") |>
  pause(1) |>
  say("And what you type") |>
  click("caption") |>
  zoom_in("caption", zoom = 1.8) |>
  type("Speed and stopping distance", replace = TRUE) |>
  pause(1.5) |>
  zoom_out() |>
  pause(1) |>
  expect_text("h3", "Speed and stopping distance") |>
  expect_text("summary", "dist") |>
  film()
```

`movie()` and the steps only describe: nothing happens before `film()`, which starts the
app and Chrome, plays the steps, writes `reactivity.mp4` and its first image,
`reactivity.jpg`, and stops both. As a movie is an ordinary value, print it to see its
steps, add some in a loop, or film it in several languages.

**The app** is a folder, a URL, an app object, or a function that returns one. Use a
function to film a package that you are working on:

```r
movie(language = "en", path = "demo.mp4", app = \() {
  pkgload::load_all()
  run_my_app()
})
```

**Steps** are `click()`, `double_click()`, `move()`, `drag()`, `type()`, `press()` for
keys, `zoom_in()` and `zoom_out()`, `pause()`, `say()` for captions, and `run_js()` for the
rest. Between steps, shinywood waits for Shiny to be idle. This is not filmed.

**Targets** are the id of an input, a CSS selector, coordinates, or `at_js()` for what is
drawn on a canvas:

```r
node <- function(label) {
  at_js("myGraph.positionOf(label)", label = label)
}
demo |> click(node("Loneliness"))
```

**Checks** are `expect_text()` and `expect_js()`. A movie also fails without them when a
target is missing, hidden or covered, when an output shows an error, or when the app
stops. The error names the step, and an image shows what the app looked like:

```
Error:
! Step 2 of 13 failed: `click("data")`.
ℹ This is what it looked like: 'reactivity-failed.jpg'.
Caused by error:
! Nothing on the page matches `"data"`.
```

## Good to know

- The app runs in real time, but the video counts in images. If images take long to make,
  animations of the app look too fast: use fewer images per second (`fps`), or a lower
  level of detail (`scale`).
- Menus drawn by the operating system are not filmed, such as the ones of
  `selectInput(selectize = FALSE)`.
- Fonts are the ones of the computer that films, so a video made on Linux looks a bit
  different from one made on a Mac.

## Film a guided tour

[trailer](https://tada.science/trailer/) writes guided tours of Shiny apps, as a pipe of
scenes. A movie can play a tour, scene by scene, with the steps of shinywood doing things
in the app while a scene shows:

```r
movie(app, "tour.mp4") |>
  trailer::tour_movie(guide) |>
  trailer::play_scene(1) |>
  trailer::play_scene("Choose a dataset") |>
  click("dataset") |>
  click("[data-value=cars]") |>
  trailer::end_tour() |>
  film()
```

See [Film a tour](https://tada.science/trailer/articles/reactivity.html).

## Learn more

- [Make a movie](https://tada.science/shinywood/articles/reactivity.html) goes through the
  example above step by step, and shows the movie.
- [Film on GitHub Actions](https://tada.science/shinywood/articles/github-actions.html) is
  about the action of this repository, `tadascience/shinywood@actions/v1`, which films when
  your website is built, rather than committing a video.
