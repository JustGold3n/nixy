use std::process::{Command, Stdio};
use std::thread;
use std::time::Duration;

use amane::{
    Center, Column, Padding, Pointer, Rectangle, Row, ScrollArea, Service, Start, Text, Weight,
    Widget, children,
};

use crate::clock::{self, Clock};
use crate::fonts;
use crate::overlay::Overlay;
use crate::theme::Theme;

const IMPORTER: &str = "@calendarEvents@";

#[derive(Debug, PartialEq)]
struct Event {
    start: i64,
    end: i64,
    time: String,
    title: String,
    calendar: String,
}

#[derive(Default)]
struct Events {
    items: Vec<Event>,
    range: Option<(i64, i64)>,
    generation: u64,
    loading: bool,
    error: Option<String>,
}

impl Service for Events {
    fn new() -> Self {
        Self::default()
    }

    fn listen() {
        loop {
            thread::sleep(Duration::from_secs(60));
            let shown = Overlay::read().calendar.shown;
            if shown {
                refresh();
            }
        }
    }
}

pub fn refresh() {
    let offset = Overlay::read().calendar_month;
    let (year, month, _) = Clock::read().today();
    let index = year * 12 + month - 1 + offset;
    let first = clock::days_since_1970(index.div_euclid(12), index.rem_euclid(12) + 1, 1);
    let start = first - (first + 4).rem_euclid(7);
    let end = start + 42;
    let generation = {
        let mut events = Events::write();
        if events.range != Some((start, end)) {
            events.items.clear();
        }
        events.range = Some((start, end));
        events.generation = events.generation.wrapping_add(1);
        events.loading = true;
        events.error = None;
        events.generation
    };
    thread::spawn(move || {
        let result = Command::new(IMPORTER)
            .args([start.to_string(), end.to_string()])
            .stderr(Stdio::null())
            .output()
            .map_err(|_| String::from("Could not load events. Open Thunderbird and retry."))
            .and_then(|output| {
                let text = String::from_utf8(output.stdout)
                    .map_err(|_| String::from("Could not read calendar events."))?;
                if output.status.success() {
                    parse(&text).map_err(String::from)
                } else {
                    let message: String = text.trim().chars().take(160).collect();
                    Err(if message.is_empty() {
                        String::from("Could not load events. Open Thunderbird and retry.")
                    } else {
                        message
                    })
                }
            });
        let mut events = Events::write();
        if events.generation != generation {
            return;
        }
        events.loading = false;
        match result {
            Ok(items) => events.items = items,
            Err(error) => events.error = Some(error),
        }
    });
}

fn parse(text: &str) -> Result<Vec<Event>, &'static str> {
    text.lines()
        .map(|line| {
            let fields: Vec<_> = line.split('\t').collect();
            if fields.len() != 5 {
                return Err("Could not read calendar events.");
            }
            let start = fields[0].parse().map_err(|_| "Invalid event date.")?;
            let end = fields[1].parse().map_err(|_| "Invalid event date.")?;
            if start >= end {
                return Err("Invalid event duration.");
            }
            Ok(Event {
                start,
                end,
                time: fields[2].to_owned(),
                title: fields[3].to_owned(),
                calendar: fields[4].to_owned(),
            })
        })
        .collect()
}

pub fn contains(day: i64) -> bool {
    Events::read()
        .items
        .iter()
        .any(|event| event.start <= day && day < event.end)
}

pub fn view(theme: &Theme, day: i64, width: f32, height: f32) -> Column {
    let events = Events::read();
    let (_, month, number) = clock::civil_date(day);
    let title = format!("{number} {} · Google", super::MONTHS[(month - 1) as usize]);
    let header = Row::new(children![
        Rectangle::new()
            .width(width - 68.0)
            .height(28.0)
            .align_child(Start, Center)
            .child(
                Text::new(title)
                    .font(fonts::BODY)
                    .size(11.0)
                    .weight(Weight::SemiBold)
                    .color(theme.text),
            ),
        Rectangle::new()
            .width(68.0)
            .height(28.0)
            .radius(8.0)
            .fill(theme.surface)
            .cursor(Pointer)
            .on_click(|_| refresh())
            .align_child(Center, Center)
            .child(
                Text::new(if events.loading {
                    "Updating…"
                } else {
                    "Refresh"
                })
                .font(fonts::BODY)
                .size(10.0)
                .color(theme.text),
            ),
    ]);
    let items: Vec<_> = events
        .items
        .iter()
        .filter(|event| event.start <= day && day < event.end)
        .map(|event| Box::new(event_row(theme, event, day, width)) as Box<dyn Widget>)
        .collect();
    let count = items.len();
    let body_height = height - 64.0;
    let body = if events.error.is_some() || count == 0 {
        let message = events.error.as_deref().unwrap_or(if events.loading {
            "Loading Google Calendar…"
        } else {
            "No events for this day."
        });
        Rectangle::new()
            .width(width)
            .height(body_height)
            .padding(Padding {
                top: 12.0,
                right: 8.0,
                bottom: 12.0,
                left: 8.0,
            })
            .align_child(Center, Center)
            .child(
                Text::new(message)
                    .wrap()
                    .max_lines(4)
                    .font(fonts::BODY)
                    .size(12.0)
                    .color(if events.error.is_some() {
                        theme.danger
                    } else {
                        theme.secondary_text
                    }),
            )
    } else {
        Rectangle::new()
            .width(width)
            .height(body_height)
            .child(ScrollArea::new(
                "calendar-events",
                Column::new(items).height(count as f32 * 48.0),
            ))
    };
    let open = Rectangle::new()
        .width(width)
        .height(24.0)
        .cursor(Pointer)
        .on_click(|_| {
            Overlay::write().calendar.hide();
            amane::spawn("thunderbird -calendar");
        })
        .align_child(Center, Center)
        .child(
            Text::new("Open in Thunderbird")
                .font(fonts::BODY)
                .size(10.0)
                .color(theme.accent),
        );
    Column::new(children![header, body, open])
        .height(height)
        .gap(6.0)
}

fn event_row(theme: &Theme, event: &Event, day: i64, width: f32) -> Rectangle {
    let time = if event.start < day && event.time != "All day" {
        "Continues"
    } else {
        &event.time
    };
    let label = Column::new(children![
        Text::new(&event.title)
            .elide()
            .max_lines(1)
            .font(fonts::BODY)
            .size(12.0)
            .color(theme.text),
        Text::new(&event.calendar)
            .elide()
            .max_lines(1)
            .font(fonts::BODY)
            .size(9.0)
            .color(theme.secondary_text),
    ])
    .gap(3.0);
    Rectangle::new()
        .width(width)
        .height(48.0)
        .align_child(Start, Center)
        .child(Row::new(children![
            Rectangle::new()
                .width(64.0)
                .height(34.0)
                .align_child(Start, Start)
                .child(
                    Text::new(time)
                        .font(fonts::BODY)
                        .size(10.0)
                        .color(theme.accent),
                ),
            Rectangle::new()
                .width(width - 64.0)
                .height(34.0)
                .child(label),
        ]))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn import_accepts_empty_and_unicode_events_and_rejects_invalid_data() {
        assert_eq!(parse("").unwrap(), Vec::<Event>::new());
        let events = parse("20776\t20778\tAll day\tDovolená\tOsobní\n").unwrap();
        assert_eq!(events[0].title, "Dovolená");
        assert_eq!(events[0].end, 20778);
        for invalid in [
            "error",
            "x\t2\t09:00\tTitle\tWork",
            "2\t2\t09:00\tTitle\tWork",
        ] {
            assert!(parse(invalid).is_err());
        }
    }
}
