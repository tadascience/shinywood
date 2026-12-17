# Reports what the browser did in outputs, so that tests can look at it.
library(shiny)

# A canvas with a disc, which can be dragged.
canvas <- "
  <canvas id='canvas' width='300' height='120' style='border: 1px solid'></canvas>
  <script>
    const canvas = document.getElementById('canvas');
    window.disc = { x: 40, y: 40 };
    let held = false;
    const paint = () => {
      const context = canvas.getContext('2d');
      context.clearRect(0, 0, 300, 120);
      context.beginPath();
      context.arc(disc.x, disc.y, 10, 0, 7);
      context.fill();
    };
    canvas.onmousedown = (e) => {
      held = Math.hypot(e.offsetX - disc.x, e.offsetY - disc.y) < 10;
    };
    canvas.onmousemove = (e) => {
      if (held && e.buttons === 1) {
        disc = { x: e.offsetX, y: e.offsetY };
        paint();
      }
    };
    canvas.onmouseup = () => { held = false; };
    canvas.ondblclick = () => Shiny.setInputValue('doubled', true);
    window.keys = [];
    document.addEventListener('keydown', (e) => {
      keys.push((e.shiftKey ? 'Shift+' : '') + e.key);
    });
    paint();
  </script>"

ui <- fluidPage(
  # The same id as the input, and before it.
  textOutput("name"),
  textInput("name", "Name", "Nobody"),
  selectInput("fruit", "Fruit", c("Apple", "Pear", "Fig")),
  sliderInput("size", "Size", 0, 100, 50),
  actionButton("slow", "Slow"),
  actionButton("error", "Error"),
  actionButton("stop", "Stop"),
  actionButton("dialog", "Dialog", onclick = "alert('Hello')"),
  div(
    style = "position: relative; width: 100px",
    actionButton("under", "Under"),
    div(id = "cover", style = "position: absolute; inset: 0; background: red")
  ),
  actionButton("invisible", "Invisible", style = "display: none"),
  HTML(canvas),
  textOutput("said"),
  textOutput("slept"),
  textOutput("failing"),
  div(style = "height: 2000px"),
  actionButton("far", "Far"),
  textOutput("reached")
)

server <- function(input, output, session) {
  output$said <- renderText(paste0(
    input$name,
    ", ",
    input$fruit,
    ", ",
    input$size,
    ", ",
    isTRUE(input$doubled),
    ", ",
    Sys.getenv("LANGUAGE"),
    ", ",
    session$request$HTTP_ACCEPT_LANGUAGE
  ))
  output$name <- renderText("An output")
  output$slept <- renderText({
    req(input$slow)
    Sys.sleep(1)
    "Done"
  })
  output$failing <- renderText(if (input$error) stop("It {broke}"))
  output$reached <- renderText(if (input$far) "Far away")
  observeEvent(input$stop, stop("Bye"))
}

shinyApp(ui, server)
