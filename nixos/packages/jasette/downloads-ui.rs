use super::*;

impl Jasette {
    pub(crate) fn bouton_telecharger(
        &self,
        piece: &Piece,
        cx: &mut Context<Self>,
    ) -> gpui::Stateful<Div> {
        let id = piece.media_id.clone();
        let busy = self.downloads.pending.contains_key(&id);
        let saved = self.downloads.saved.contains(&id);
        let piece = piece.clone();
        div()
            .id(SharedString::from(format!("download-{id}")))
            .absolute()
            .top(px(8.))
            .right(px(8.))
            .size(px(32.))
            .rounded(rayon(10.))
            .flex()
            .items_center()
            .justify_center()
            .bg(hsla(0., 0., 0., 0.78))
            .cursor_pointer()
            .hover(|s| s.bg(hsla(0., 0., 0., 0.95)))
            .child(icone(
                if busy {
                    "ellipsis"
                } else if saved {
                    "check"
                } else {
                    "download"
                },
                18.,
                blanc(1.),
            ))
            .tooltip(move |window, cx| {
                gpui_component::tooltip::Tooltip::new(if busy {
                    ouverts::tr("Téléchargement…", "Downloading…")
                } else if saved {
                    ouverts::tr(
                        "Enregistré · télécharger à nouveau",
                        "Saved · download again",
                    )
                } else {
                    ouverts::tr("Télécharger", "Download")
                })
                .build(window, cx)
            })
            .on_click(cx.listener(move |this, _, _, cx| {
                cx.stop_propagation();
                this.enregistrer_piece(&piece, cx);
            }))
    }

    pub(crate) fn enregistrer_piece(&mut self, piece: &Piece, cx: &mut Context<Self>) {
        let id = piece.media_id.clone();
        if id.is_empty() || self.downloads.pending.contains_key(&id) {
            return;
        }
        self.downloads.pending.insert(id.clone(), None);
        let directory =
            PathBuf::from(std::env::var_os("HOME").unwrap_or_else(|| "/".into())).join("Downloads");
        let name = downloads::filename(&piece.name, &piece.mime);
        let choice = cx.prompt_for_new_path(&directory, Some(&name));
        let piece = piece.clone();
        cx.spawn(async move |this, cx| match choice.await {
            Ok(Ok(Some(target))) => {
                let _ = this.update(cx, |this, cx| {
                    if let Some(source) = downloads::original_path(
                        this.originaux.get(&id),
                        this.medias.get(&id),
                        vignette_possible(&piece),
                    ) {
                        this.copier_telechargement(id, source, target, cx);
                    } else {
                        this.downloads.pending.insert(id.clone(), Some(target));
                        this.originaux.remove(&id);
                        this.telecharger_original(&piece);
                    }
                    cx.notify();
                });
            }
            result => {
                let error = match result {
                    Ok(Ok(None)) => None,
                    Ok(Err(error)) => Some(error.to_string()),
                    Err(error) => Some(error.to_string()),
                    _ => unreachable!(),
                };
                let _ = this.update(cx, |this, cx| {
                    this.downloads.pending.remove(&id);
                    if let Some(error) = error {
                        this.erreur = Some(format!(
                            "{}: {error}",
                            ouverts::tr("Enregistrement impossible", "Could not save media")
                        ));
                    }
                    cx.notify();
                });
            }
        })
        .detach();
        cx.notify();
    }

    pub(crate) fn copier_telechargement(
        &mut self,
        id: String,
        source: PathBuf,
        target: PathBuf,
        cx: &mut Context<Self>,
    ) {
        cx.spawn(async move |this, cx| {
            let result = cx
                .background_executor()
                .spawn(async move { downloads::save(&source, &target) })
                .await;
            let _ = this.update(cx, |this, cx| {
                this.downloads.pending.remove(&id);
                match result {
                    Ok(()) => {
                        this.downloads.saved.insert(id);
                    }
                    Err(error) => {
                        this.erreur = Some(format!(
                            "{}: {error}",
                            ouverts::tr("Enregistrement impossible", "Could not save media")
                        ))
                    }
                }
                cx.notify();
            });
        })
        .detach();
    }

    pub(crate) fn lancer_telechargements(&mut self, cx: &mut Context<Self>) {
        for (id, source, target) in std::mem::take(&mut self.downloads.ready) {
            self.copier_telechargement(id, source, target, cx);
        }
    }

    pub(crate) fn recevoir_telechargement(&mut self, value: &Value) {
        let id = value["media_id"].as_str().unwrap_or_default();
        let full = value.get("full").and_then(Value::as_bool).unwrap_or(true);
        let path = value["path"]
            .as_str()
            .filter(|path| !path.is_empty())
            .map(std::path::Path::new);
        if self.downloads.received(id, path, full) {
            self.erreur = Some(
                ouverts::tr(
                    "Téléchargement impossible. Réessayez.",
                    "Could not download media. Try again.",
                )
                .into(),
            );
        }
    }
}
