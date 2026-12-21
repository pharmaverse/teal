skip_if_not_installed("shinytest2")
skip_if_not_installed("rvest")

# A module whose output echoes its input, to check the input binding after lazy injection.
lazy_echo_module <- function(label) {
  module(
    label = label,
    ui = function(id) {
      ns <- NS(id)
      tags$div(
        tags$p(id = ns("marker"), paste("UI of", label)),
        numericInput(ns("n"), "n", value = 1),
        textOutput(ns("echo"))
      )
    },
    server = function(id, data) {
      moduleServer(id, function(input, output, session) {
        output$echo <- renderText(paste0("echo:", input$n))
      })
    }
  )
}

lazy_app <- function(lazy) {
  app <- init(
    data = simple_teal_data(),
    modules = modules(
      lazy_echo_module("Module 1"),
      lazy_echo_module("Module 2")
    )
  )
  # TealAppDriver sets `teal_options` in the server only; this option is also read when building the UI.
  orig_ui <- app$ui
  app$ui <- function(request) {
    options(teal.lazy_module_ui = lazy)
    orig_ui(request)
  }
  TealAppDriver$new(app, teal_options = list(teal.lazy_module_ui = lazy))
}

module_marker_exists <- function(app, module_id) {
  app$get_js(sprintf(
    "document.getElementById('teal-teal_modules-nav-%s-module-marker') !== null",
    module_id
  ))
}

test_that("e2e: with lazy module UI the UI of a non-active module is not rendered at startup", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = TRUE)
  on.exit(app$stop())

  expect_true(module_marker_exists(app, "module_1"))
  expect_false(module_marker_exists(app, "module_2"))
})

test_that("e2e: with lazy module UI the module UI is injected on first activation and its inputs work", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = TRUE)
  on.exit(app$stop())

  app$navigate_teal_tab("Module 2")
  app$wait_for_idle()

  expect_true(module_marker_exists(app, "module_2"))
  expect_identical(app$get_text("#teal-teal_modules-nav-module_2-module-echo"), "echo:1")

  app$set_input("teal-teal_modules-nav-module_2-module-n", 5)
  expect_identical(app$get_text("#teal-teal_modules-nav-module_2-module-echo"), "echo:5")
})

test_that("e2e: with lazy module UI updates sent when the module server starts reach the injected inputs", {
  skip_if_too_deep(5)
  update_module <- module(
    label = "Module 2",
    ui = function(id) selectInput(NS(id, "sel"), "sel", choices = "initial"),
    server = function(id, data) {
      moduleServer(id, function(input, output, session) {
        updateSelectInput(session, "sel", choices = c("initial", "updated"), selected = "updated")
      })
    }
  )
  app <- init(data = simple_teal_data(), modules = modules(lazy_echo_module("Module 1"), update_module))
  orig_ui <- app$ui
  app$ui <- function(request) {
    options(teal.lazy_module_ui = TRUE)
    orig_ui(request)
  }
  app <- TealAppDriver$new(app, teal_options = list(teal.lazy_module_ui = TRUE))
  on.exit(app$stop())

  app$navigate_teal_tab("Module 2")
  app$wait_for_idle()

  expect_identical(app$get_value(input = "teal-teal_modules-nav-module_2-module-sel"), "updated")
})

test_that("e2e: with lazy module UI the initially active module works", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = TRUE)
  on.exit(app$stop())

  expect_identical(app$get_text("#teal-teal_modules-nav-module_1-module-echo"), "echo:1")
  app$set_input("teal-teal_modules-nav-module_1-module-n", 3)
  expect_identical(app$get_text("#teal-teal_modules-nav-module_1-module-echo"), "echo:3")
})

test_that("e2e: with lazy module UI switching back keeps the module state", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = TRUE)
  on.exit(app$stop())

  app$set_input("teal-teal_modules-nav-module_1-module-n", 7)
  app$navigate_teal_tab("Module 2")
  app$wait_for_idle()
  app$navigate_teal_tab("Module 1")
  app$wait_for_idle()

  expect_identical(app$get_text("#teal-teal_modules-nav-module_1-module-echo"), "echo:7")
})

module_shell_exists <- function(app, module_id) {
  app$get_js(sprintf(
    "document.querySelector('#teal-teal_modules-nav-%s-wrapper .teal-sidebar') !== null",
    module_id
  ))
}

test_that("e2e: with lazy module UI the module shell is built on first activation and its sidebar works", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = TRUE)
  on.exit(app$stop())

  expect_true(module_shell_exists(app, "module_1"))
  expect_false(module_shell_exists(app, "module_2"))

  app$navigate_teal_tab("Module 2")
  app$wait_for_idle()

  expect_true(module_shell_exists(app, "module_2"))
  expect_true(app$get_js(
    "document.querySelector('#teal-teal_modules-nav-module_2-wrapper > .bslib-sidebar-layout > .sidebar-toggle-buttons')
      !== null"
  ))
  expect_match(app$get_text("#teal-teal_modules-nav-module_2-data_summary-table"), "iris", fixed = TRUE)
})

test_that("e2e: without lazy module UI all module UIs are rendered at startup", {
  skip_if_too_deep(5)
  app <- lazy_app(lazy = FALSE)
  on.exit(app$stop())

  expect_true(module_marker_exists(app, "module_1"))
  expect_true(module_marker_exists(app, "module_2"))
})

# Edge cases: teal used as a shiny module, data from a teal_data_module (once = TRUE / FALSE), and both.
lazy_data_module <- function(label) {
  module(
    label = label,
    datanames = "iris",
    ui = function(id) tagList(selectInput(NS(id, "sel"), "sel", choices = "initial"), textOutput(NS(id, "rows"))),
    server = function(id, data) {
      moduleServer(id, function(input, output, session) {
        updateSelectInput(session, "sel", choices = c("initial", "updated"), selected = "updated")
        output$rows <- renderText(paste0("rows:", nrow(data()[["iris"]])))
      })
    }
  )
}

lazy_data_modules <- function() {
  modules(lazy_data_module("Module 1"), lazy_data_module("Module 2"), lazy_data_module("Module 3"))
}

lazy_teal_data_module <- function(once) {
  teal_data_module(
    ui = function(id) {
      tagList(
        numericInput(NS(id, "iris_rows"), "iris rows", min = 1, max = 150, value = 10),
        actionButton(NS(id, "submit"), "Submit")
      )
    },
    server = function(id, ...) {
      moduleServer(id, function(input, output, session) {
        eventReactive(input$submit, teal_data(iris = head(iris, input$iris_rows)))
      })
    },
    once = once
  )
}

open_tab <- function(app, label) {
  app$run_js(sprintf("$('.dropdown-menu a:contains(\"%s\")').click()", label))
  app$wait_for_idle()
}

expect_module_ready <- function(app, module_id, rows) {
  prefix <- sprintf("teal-teal_modules-nav-%s-module-", module_id)
  expect_identical(app$get_value(input = paste0(prefix, "sel")), "updated")
  expect_identical(app$get_text(paste0("#", prefix, "rows")), paste0("rows:", rows))
}

load_data <- function(app, rows) {
  app$set_inputs("teal-teal_data_module-iris_rows" = rows)
  app$click("teal-teal_data_module-submit")
  app$wait_for_idle()
}

close_data_modal <- function(app) {
  app$run_js("$('#teal-close_teal_data_module_modal button').click()")
  app$wait_for_idle()
}

reload_data <- function(app, rows) {
  app$click("teal-open_teal_data_module_ui")
  app$wait_for_idle()
  load_data(app, rows)
  close_data_modal(app)
}

# The option is set inside the app (UI and server), so both are built with the same value
# whatever the option is in the process running the tests.
teal_as_shiny_module <- function(data, lazy = TRUE) {
  mods <- lazy_data_modules()
  shinytest2::AppDriver$new(
    shinyApp(
      ui = function(request) {
        options(teal.lazy_module_ui = lazy)
        bslib::page_fluid(ui_teal("teal", mods))
      },
      server = function(input, output, session) {
        options(teal.lazy_module_ui = lazy)
        srv_teal("teal", data = data, modules = mods)
      }
    ),
    height = 1000,
    width = 1000
  )
}

test_that("e2e: lazy module UI works when teal is used as a shiny module", {
  skip_if_too_deep(5)
  app <- teal_as_shiny_module(teal_data(iris = iris))
  on.exit(app$stop())
  app$wait_for_idle()

  expect_module_ready(app, "module_1", 150)
  open_tab(app, "Module 2")
  expect_module_ready(app, "module_2", 150)
})

test_that("e2e: lazy module UI works with a teal_data_module (once = TRUE)", {
  skip_if_too_deep(5)
  app <- TealAppDriver$new(init(data = lazy_teal_data_module(once = TRUE), modules = lazy_data_modules()))
  on.exit(app$stop())

  load_data(app, 10)
  expect_module_ready(app, "module_1", 10)
  open_tab(app, "Module 2")
  expect_module_ready(app, "module_2", 10)
})

test_that("e2e: lazy module UI works with a teal_data_module (once = FALSE) when data is reloaded", {
  skip_if_too_deep(5)
  app <- TealAppDriver$new(init(data = lazy_teal_data_module(once = FALSE), modules = lazy_data_modules()))
  on.exit(app$stop())

  load_data(app, 10)
  close_data_modal(app)
  open_tab(app, "Module 2")
  expect_module_ready(app, "module_2", 10)

  reload_data(app, 20)
  expect_module_ready(app, "module_2", 20)
  open_tab(app, "Module 3")
  expect_module_ready(app, "module_3", 20)
  open_tab(app, "Module 1")
  expect_module_ready(app, "module_1", 20)
})

test_that("e2e: lazy module UI works when teal is a shiny module with a teal_data_module (once = FALSE)", {
  skip_if_too_deep(5)
  app <- teal_as_shiny_module(lazy_teal_data_module(once = FALSE))
  on.exit(app$stop())
  app$wait_for_idle()

  load_data(app, 10)
  close_data_modal(app)
  expect_module_ready(app, "module_1", 10)
  open_tab(app, "Module 2")
  expect_module_ready(app, "module_2", 10)

  reload_data(app, 20)
  expect_module_ready(app, "module_2", 20)
  open_tab(app, "Module 3")
  expect_module_ready(app, "module_3", 20)
})

test_that("e2e: without lazy module UI teal works when used as a shiny module", {
  skip_if_too_deep(5)
  app <- teal_as_shiny_module(teal_data(iris = iris), lazy = FALSE)
  on.exit(app$stop())
  app$wait_for_idle()

  expect_module_ready(app, "module_1", 150)
  open_tab(app, "Module 2")
  expect_module_ready(app, "module_2", 150)
})

test_that("e2e: without lazy module UI teal works as a shiny module with a teal_data_module (once = FALSE)", {
  skip_if_too_deep(5)
  app <- teal_as_shiny_module(lazy_teal_data_module(once = FALSE), lazy = FALSE)
  on.exit(app$stop())
  app$wait_for_idle()

  load_data(app, 10)
  close_data_modal(app)
  expect_module_ready(app, "module_1", 10)
  open_tab(app, "Module 2")
  expect_module_ready(app, "module_2", 10)

  reload_data(app, 20)
  expect_module_ready(app, "module_2", 20)
  open_tab(app, "Module 3")
  expect_module_ready(app, "module_3", 20)
})
