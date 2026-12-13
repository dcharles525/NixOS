import { App, Astal, Gdk, Gtk } from "astal/gtk4"
import GLib from "gi://GLib"
import { Variable } from "astal"
import { readFile } from "astal/file"

// Battery popover: charge, rate, health and charge limits, all read from
// /sys/class/power_supply. Same layout and poll-while-open rule as System.
// Charge limits are read-only here; writing them needs root.

const BAT = "/sys/class/power_supply/BAT0"
const HAS_BAT = GLib.file_test(BAT, GLib.FileTest.EXISTS)

interface Bat {
  capacity: number   // 0-1
  status: string
  energyNow: number  // Wh
  energyFull: number
  energyDesign: number
  power: number      // W, always positive
  cycles: number
  start: number      // charge_control_start_threshold, %
  end: number        // charge_control_end_threshold, %
  voltage: number    // V
  model: string
  tech: string
}

function str(name: string): string {
  try {
    return readFile(`${BAT}/${name}`).trim()
  } catch {
    return ""
  }
}

function num(name: string): number {
  return parseInt(str(name), 10) || 0
}

// sysfs reports energy in µWh, power in µW and voltage in µV.
function sample(): Bat {
  return {
    capacity: num("capacity") / 100,
    status: str("status"),
    energyNow: num("energy_now") / 1e6,
    energyFull: num("energy_full") / 1e6,
    energyDesign: num("energy_full_design") / 1e6,
    power: Math.abs(num("power_now")) / 1e6,
    cycles: num("cycle_count"),
    start: num("charge_control_start_threshold"),
    end: num("charge_control_end_threshold"),
    voltage: num("voltage_now") / 1e6,
    model: [str("manufacturer"), str("model_name")].join(" ").trim(),
    tech: str("technology"),
  }
}

const bat = Variable<Bat>(HAS_BAT ? sample() : ({} as Bat))
  .poll(5000, () => (HAS_BAT ? sample() : bat.get()))
bat.stopPoll()

function pct(f: number): string {
  return `${Math.round(f * 100)}%`
}

function hm(hours: number): string {
  const h = Math.floor(hours)
  const m = Math.round((hours - h) * 60)
  return h ? `${h}h ${m}m` : `${m}m`
}

function health(b: Bat): number {
  return b.energyDesign ? b.energyFull / b.energyDesign : 0
}

// Time left from the current draw. Empty when on AC and idle.
function eta(b: Bat): string {
  if (b.power < 0.1) return ""
  if (b.status === "Discharging") {
    return `${hm(b.energyNow / b.power)} left`
  }
  if (b.status === "Charging") {
    return `${hm((b.energyFull - b.energyNow) / b.power)} to full`
  }
  return ""
}

function rate(b: Bat): string {
  const parts = [b.status]
  if (b.power >= 0.1) parts.push(`${b.power.toFixed(1)} W`)
  const t = eta(b)
  if (t) parts.push(t)
  return parts.join(" · ")
}

function limits(b: Bat): string {
  if (b.start === 0 && b.end === 100) return "none (charges to 100%)"
  return `starts at ${b.start}% · stops at ${b.end}%`
}

function Meter({ icon, title, value, detail }: {
  icon: string
  title: string
  value: (b: Bat) => number
  detail: (b: Bat) => string
}) {
  return (
    <box
      cssClasses={["sys-row"]}
      orientation={Gtk.Orientation.VERTICAL}
      spacing={4}
    >
      <box orientation={Gtk.Orientation.HORIZONTAL} spacing={8}>
        <label cssClasses={["wifi-icon-inline"]} label={icon} />
        <label cssClasses={["sys-title"]} label={title} xalign={0} hexpand />
        <label cssClasses={["ep-pct"]} label={bat((b) => pct(value(b)))} />
      </box>
      <levelbar
        cssClasses={["sys-bar"]}
        minValue={0}
        maxValue={1}
        value={bat((b) => value(b))}
      />
      <label
        cssClasses={["hint"]}
        label={bat((b) => detail(b))}
        xalign={0}
      />
    </box>
  )
}

function Row({ title, value }: {
  title: string
  value: (b: Bat) => string
}) {
  return (
    <box orientation={Gtk.Orientation.HORIZONTAL} spacing={8}>
      <label label={title} xalign={0} hexpand />
      <label cssClasses={["ep-pct"]} label={bat((b) => value(b))} />
    </box>
  )
}

export default function Battery(monitor: Gdk.Monitor) {
  const { TOP, RIGHT } = Astal.WindowAnchor
  const name = `battery-${monitor.connector}`

  return (
    <window
      name={name}
      namespace="ags-popover"
      cssClasses={["popover"]}
      gdkmonitor={monitor}
      application={App}
      exclusivity={Astal.Exclusivity.IGNORE}
      keymode={Astal.Keymode.ON_DEMAND}
      layer={Astal.Layer.OVERLAY}
      anchor={TOP | RIGHT}
      marginTop={56}
      marginRight={0}
      visible={false}
      setup={(self) => {
        self.connect("notify::visible", () => {
          const anyOpen = App.get_windows().some((w) =>
            w.name.startsWith("battery-") && w.visible)
          if (anyOpen && HAS_BAT) bat.set(sample())
          if (anyOpen && !bat.isPolling()) bat.startPoll()
          if (!anyOpen) bat.stopPoll()
        })
      }}
      onKeyPressed={(_self, keyval) => {
        if (keyval === Gdk.KEY_Escape) {
          App.get_window(name)?.set_visible(false)
        }
      }}
    >
      <box
        cssClasses={["popover-body"]}
        orientation={Gtk.Orientation.VERTICAL}
        spacing={12}
        widthRequest={360}
        hexpand={false}
        halign={Gtk.Align.END}
      >
        <label cssClasses={["popover-title"]} label="Battery" xalign={0} />

        {HAS_BAT ? (
          <box orientation={Gtk.Orientation.VERTICAL} spacing={12}>
            <Meter
              icon="󰁹"
              title="Charge"
              value={(b) => b.capacity}
              detail={(b) =>
                `${b.energyNow.toFixed(1)} / ` +
                `${b.energyFull.toFixed(1)} Wh · ${rate(b)}`}
            />
            <Meter
              icon="󰂑"
              title="Health"
              value={health}
              detail={(b) =>
                `${b.energyFull.toFixed(1)} of ` +
                `${b.energyDesign.toFixed(1)} Wh design · ` +
                `${b.cycles} cycles`}
            />
            <box
              cssClasses={["sys-row"]}
              orientation={Gtk.Orientation.VERTICAL}
              spacing={4}
            >
              <Row title="Charge limit" value={limits} />
              <Row
                title="Voltage"
                value={(b) => `${b.voltage.toFixed(1)} V`}
              />
              <Row title="Cell" value={(b) => `${b.model} · ${b.tech}`} />
            </box>
          </box>
        ) : (
          <label cssClasses={["hint"]} label="No battery" xalign={0} />
        )}

        <label cssClasses={["hint"]} label="Esc closes" xalign={1} />
      </box>
    </window>
  )
}
