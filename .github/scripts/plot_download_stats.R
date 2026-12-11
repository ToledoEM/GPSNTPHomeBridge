#!/usr/bin/env Rscript

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(xkcd)
  library(showtext)
  library(patchwork)
})

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 3) stop("usage: plot_download_stats.R <in.csv> <out.png> <font.ttf>")
in_csv <- args[1]; out_png <- args[2]; font_ttf <- args[3]

font_add("xkcd", font_ttf)
showtext_auto()
showtext_opts(dpi = 150)

BLUE <- "#2a78d6"
ORANGE <- "#eb6834"
INK <- "#52514e"
PALETTE <- c(BLUE, ORANGE, "#3a9e5c", "#8e5bd6", "#c9a227", "#d64f8e")

d <- read.csv(in_csv, stringsAsFactors = FALSE)

weeks <- sort(unique(d$week))
d$x <- match(d$week, weeks)
tags <- sort(unique(d$tag))
d$tag <- factor(d$tag, levels = tags)
tag_colours <- setNames(rep_len(PALETTE, length(tags)), tags)

base_theme <- theme_xkcd() +
  theme(text = element_text(family = "xkcd", size = 12),
        legend.title = element_blank(),
        legend.position = "top")

x_scale <- scale_x_continuous(breaks = seq_along(weeks), labels = weeks)
x_range <- c(0.5, length(weeks) + 0.5)

last_week <- d %>% filter(x == max(x))

# Tag aesthetics stay on the layers: xkcdaxis() adds a layer that inherits
# the plot-level aes() but gets data without a tag column.
p1 <- ggplot(d, aes(x = x, y = downloads)) +
  geom_line(aes(colour = tag, group = tag), linewidth = 1) +
  geom_point(aes(colour = tag), size = 2.5) +
  geom_text(data = last_week, aes(label = downloads, colour = tag), vjust = -1,
            family = "xkcd", size = 4, show.legend = FALSE) +
  scale_colour_manual(values = tag_colours) +
  x_scale +
  xkcdaxis(xrange = x_range, yrange = c(0, max(d$downloads) * 1.25)) +
  labs(title = "Cumulative downloads per tag", x = NULL, y = NULL) +
  base_theme

weekly_tot <- d %>% group_by(x) %>% summarise(n = sum(weekly_new), .groups = "drop")

p2 <- ggplot(d, aes(x = x, y = weekly_new)) +
  geom_col(aes(fill = tag), width = 0.6) +
  geom_text(data = weekly_tot, aes(x = x, y = n, label = n), inherit.aes = FALSE,
            vjust = -0.7, family = "xkcd", size = 4, colour = INK) +
  scale_fill_manual(values = tag_colours) +
  x_scale +
  xkcdaxis(xrange = x_range, yrange = c(0, max(1, weekly_tot$n) * 1.25)) +
  labs(title = "New downloads per week", x = NULL, y = NULL) +
  base_theme

plot <- p1 / p2 +
  plot_annotation(
    caption = paste("GitHub release asset downloads as of", max(d$date)),
    theme = theme(plot.caption = element_text(family = "xkcd", size = 10, colour = INK))
  )

ggsave(out_png, plot, width = 11, height = 9.5, dpi = 150, bg = "white")
cat("wrote", out_png, "\n")
