# Picom_Config

My customized flashfocus (focus visualized-warning) configuration files

# Table of Contents

- [Picom_Config](#picom_config)
- [Context](#context)
  - [Flashfocus](#flashfocus)
  - [Configurations](#configurations)
  - [Reference](#reference)

Created by [gh-md-toc](https://github.com/ekalinin/github-markdown-toc)

# Context

## Flashfocus

- Flashfocus shows visualized-warning when focus changes by changing opacity of window
- Flashfocus is actually an __ADDITIONAL__ filter overlayed to application window that needs picom or other compositor to change opacity of window
- Additional settings in picom is needed, check reference quick start section for details

## Configurations

- `flashfocus_transparency.yml`
  - Default opacity: 0.6
  - Flash_opacity: 0.0
- `flashfocus_crystal.yml`
  - Default opacity: 0.7
  - Flash_opacity: 0.1
- `flashfocus_intermediate.yml`
  - Default opacity: 0.8
  - Flash_opacity: 0.2
- `flashfocus_blur.yml`
  - Default opacity: 0.9
  - Flash_opacity: 0.3
- `flashfocus_opaque.yml`
  - Default opacity: 1.0
  - Flash_opacity: 0.4
- `flashfocus.yml`
  - The configuration flashfocus reads; created from `flashfocus_transparency.yml` when missing
  - Set it in flashfocus mode (custom mode `f`, within `config/i3/config.d/i3_custom.config`):
    - `o`: window opacity (normal opacity of every window), 0.1~1.0
    - `f`: flash opacity (a newly focused window dims to it, then fades back), 0.0~0.9
    - `s`: show the current window and flash opacity
  - The first change turns a link to a preset into a copy, so the preset files never change
  - The preset files above are still used by the installers and the sway configuration

## Reference

- https://github.com/fennerm/flashfocus
