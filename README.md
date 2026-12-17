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
  type("Speed and stopping distance", replace = TRUE) |>
  pause(1.5) |>
  expect_text("h3", "Speed and stopping distance") |>
  expect_text("summary", "dist") |>
  film()
```

`movie()` and the steps only describe: nothing happens before `film()`, which starts the
app and Chrome, plays the steps, writes `reactivity.mp4` and its first image,
`reactivity.jpg`, and stops both. As a movie is an ordinary value, print it to see its
steps, add some in a loop, or film it in several languages.

[Make a movie](https://tada.science/shinywood/articles/reactivity.html) goes through it step
by step, and shows the result.

**The app** is a folder, a URL, an app object, or a function that returns one. Use a
function to film a package that you are working on:

```r
movie(language = "en", path = "demo.mp4", app = \() {
  pkgload::load_all()
  run_my_app()
})
```

**Steps** are `click()`, `double_click()`, `move()`, `drag()`, `type()`, `press()` for
keys, `pause()`, `say()` for captions, and `run_js()` for the rest. Between steps,
shinywood waits for Shiny to be idle. This is not filmed.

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
! Step 2 of 10 failed: `click("data")`.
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

## On GitHub Actions

Film the demo when the website is built, rather than committing a video. This repository
is also an action, which installs shinywood and what it needs, and runs your script:

```yaml
jobs:
  website:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - uses: r-lib/actions/setup-r@v2
        with:
          use-public-rspm: true
      # What the app needs. Here, the app is a package.
      - uses: r-lib/actions/setup-r-dependencies@v2
        with:
          extra-packages: any::pkgload
      - uses: tadascience/shinywood@main
        with:
          script: website/demo.R
      # Then build the website, with the video.
```

Here, `website/demo.R` could be:

```r
library(shinywood)

# The app of the package in this repository
app <- function() {
  pkgload::load_all()
  run_my_app()
}

movie(app, "website/demo.mp4") |>
  say("Choose a dataset") |>
  click("dataset") |>
  click("[data-value=cars]") |>
  pause(2) |>
  expect_text("summary", "dist") |>
  film()
```

The video goes where the script says, from the root of the repository: `website/demo.mp4`,
with its first image next to it, `website/demo.jpg`. They are there for the next steps of the job, and not kept after it. To download them from the
page of the workflow, add a step:

```yaml
      - uses: actions/upload-artifact@v7
        with:
          name: demo
          path: website/demo.*
```

When a step of the movie fails, so does the workflow, and the image of what the app looked
like is in its artifacts. Without `script`, the action only installs, for a website that
films while it is built, such as
[the one of shinywood](https://tada.science/shinywood/articles/reactivity.html).

It runs on Linux, macOS and Windows, with the Chrome of the machine. To choose a version,
so that the movie does not change with it, use `chrome-version`, such as `133.0.6943.141`.
It is then installed with the
[action of chromote](https://rstudio.github.io/chromote/articles/github-actions.html).

## On a web page

Show the first image while the video loads, describe it for people who cannot see it, and
do not play it by itself for people who prefer less motion:

```html
<video id="demo" src="demo.mp4" poster="demo.jpg" width="1280" height="720"
  muted loop playsinline controls aria-label="What happens in the video"></video>
<script>
  if (matchMedia("(prefers-reduced-motion: no-preference)").matches) {
    document.getElementById("demo").play();
  }
</script>
```
