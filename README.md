# factory-data-gui

Retired desktop application that made factory data files for STM32F767ZI boards.

**Use [factory-station](https://github.com/soccentric-lyra/factory-station) instead.** It contains the same file generators and the same command line, and it can also write the files to a board. This repository is kept for history. Do not add features here.

## What it did

- Generated `.sys` (system information), `.cal` (calibration) and `.diag` (diagnostic map) files from CSV
- Checked the CSV data against product rules before writing
- Tracked units, batches and a manifest in a Git checkout of the artifacts repository
- Generated C code for reading the files

## Status

Retired. In the last run on Linux, 84 tests passed and one interface test failed (`test_pages_work_inside_the_artifacts_clone`). The default artifacts address in `core/workspace.py` names the old `soccentric-stm32` organization and no longer works.

## Running the old version

You need Python 3.10 or newer and GNU Make.

```bash
git clone https://github.com/soccentric-lyra/factory-data-gui.git
cd factory-data-gui
make deps    # create .venv and install PySide6
make gui
```

The command line needs no extra packages:

```bash
python3 factory_data_cli.py check sys examples/sys.csv
python3 factory_data_cli.py generate sys examples/sys.csv --out out
python3 factory_data_cli.py verify out
```

In `factory-station`, the same commands are available as `hwval-factory-data`.

## Commands

| Command | Purpose |
|---|---|
| `make gui` | Start the application |
| `make deps` | Create `.venv` and install PySide6 |
| `make test` | Run the tests; needs `pytest` |
| `make lint` | Run ruff; needs `ruff` |
| `make docker-test` | Run the tests in a container that has both tools |
| `make build` | Build a package for this operating system; needs PyInstaller |
| `make help` | List the main targets |

## Repository layout

| Path | Contents |
|---|---|
| `core/` | File formats, CSV generators, rules, units and batches |
| `gui/` | PySide6 interface |
| `factory_data_gui.py`, `factory_data_cli.py` | Entry points |
| `examples/` | Sample CSV files |
| `packaging/` | Package scripts |
| `tests/` | Python and C tests |

## How it fits

![How factory-data-gui fits in](docs/diagrams/system.drawio.svg)

Its successor is `factory-station`; open changes there. No current code connection to other repositories was confirmed, so it is unconnected in the diagram.

## Documentation

- [Getting started](docs/getting-started.md)
- [Overview](docs/overview.md)
- [Changelog](CHANGELOG.md)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Report security problems as described in [SECURITY.md](SECURITY.md), not in a public issue.

## License

Dual licensed: AGPL-3.0-only ([LICENSE](LICENSE)) or a [proprietary license](LICENSE-PROPRIETARY.md). Third-party code keeps its own license.
