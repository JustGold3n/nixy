use std::cell::RefCell;
use std::sync::Mutex;

use smithay_client_toolkit::reexports::protocols::xdg::activation::v1::client::{
    xdg_activation_token_v1::{self, XdgActivationTokenV1},
    xdg_activation_v1::XdgActivationV1,
};
use wayland_client::{Connection, Dispatch, QueueHandle, delegate_noop};
use wayland_client::protocol::{wl_seat::WlSeat, wl_surface::WlSurface};

use super::WaylandState;

type Callback = Box<dyn FnOnce(Option<String>) + Send>;

pub(super) struct Pending(Mutex<Option<Callback>>);

#[derive(Clone)]
pub(super) struct Input {
    pub manager: XdgActivationV1,
    pub qh: QueueHandle<WaylandState>,
    pub seat: WlSeat,
    pub surface: WlSurface,
    pub serial: u32,
}

thread_local! {
    // Only present while dispatching the click that authorizes activation.
    pub(super) static INPUT: RefCell<Option<Input>> = const { RefCell::new(None) };
}

pub(crate) fn with_token(callback: impl FnOnce(Option<String>) + Send + 'static) {
    let input = INPUT.with_borrow(Clone::clone);
    let Some(input) = input else {
        callback(None);
        return;
    };

    let token = input.manager.get_activation_token(
        &input.qh, Pending(Mutex::new(Some(Box::new(callback)))),
    );
    token.set_serial(input.serial, &input.seat);
    token.set_surface(&input.surface);
    token.commit();
}

impl Dispatch<XdgActivationTokenV1, Pending> for WaylandState {
    fn event(
        _: &mut Self,
        token: &XdgActivationTokenV1,
        event: xdg_activation_token_v1::Event,
        pending: &Pending,
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        if let xdg_activation_token_v1::Event::Done { token: value } = event {
            token.destroy();
            if let Some(callback) = pending.0.lock().unwrap().take() {
                callback((!value.is_empty()).then_some(value));
            }
        }
    }
}

delegate_noop!(WaylandState: XdgActivationV1);
