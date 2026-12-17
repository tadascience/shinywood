# shinywood

R package that films demos of Shiny apps. A scenario is described with `movie()` and
steps, and `film()` plays it in Chrome, without a window, and makes an MP4 file.

## Build and test

Run R with English messages:

```sh
LANGUAGE=en Rscript -e 'devtools::document()'
LANGUAGE=en Rscript -e 'devtools::test()'
LANGUAGE=en Rscript -e 'devtools::check()'
LANGUAGE=en Rscript inst/demo.R  # With the package installed
```

The tests that film need Chrome, and av or `ffmpeg`. They take about a minute in all:
run one file with `devtools::test(filter = "film")`. After changing what is drawn, look
at a video: tests do not see it.

## Where things are

| Path | Content |
| --- | --- |
| `R/movie.R`, `R/steps.R` | Describe a movie. Nothing here touches the app before it is filmed |
| `R/film.R` | Play the steps, and encode the video |
| `R/stage.R` | Chrome: images, pointer, keyboard, waiting |
| `R/app.R` | The process of the app |
| `action.yml` | The GitHub action, tried by `.github/workflows/action.yaml` |
| `inst/js/shinywood.js` | In the page: idle, targets, checks, and drawing the pointer and captions |

The website uses the template `tadascience/tada.pkgdown`. Its article films an app each time
it is built.

## Design

- **On chromote, without shinytest2.** Outside of tests, `AppDriver$new()` stops with the
  "On CRAN" skip of testthat unless an environment variable is set, `$stop()` leaves Chrome
  running, it sets `shiny.testmode`, and it needs three times as many packages. What we
  would use of it is small (checked with shinytest2 0.4.1, 2026-12-17).
- **Steps describe, `film()` acts.** One function owns the app and Chrome, so it can always
  stop them, also when the code of the user fails between two steps.
- **No step may pass silently when it did not do what it says.** A wrong video is worse than
  an error. Errors name the step.
- **Time is counted in images.** Waiting is never filmed, and steps never wait for a
  fixed time.
- **The state is in R, the page only draws it,** so that it survives a page that reloads.
- **Each film has its own Chrome,** never the one that chromote shares.

## Conventions

- Roxygen with markdown, testthat 3e, native pipe, formatted with Air.
- Names do not mask functions of base R and its default packages.
- macOS machines are few on GitHub: no macOS jobs in pull requests, and one at most for
  each push to `main`.
- Videos are never committed.
- The tag `actions/v1` of the action moves only when the maintainer says so: see
  `action.yml`.
