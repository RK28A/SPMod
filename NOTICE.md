# better-SPMod (Objective-C base)

This branch is the Objective-C base of SPMod, forked from the Taurus project
and used under the MIT License. The original copyright and license are preserved
in `LICENSE`; full credit to the Taurus contributors.

On top of this base, SPMod adds its own settings menu and theme system.

## Taurus 2

These come from Taurus 2 (<https://gitlab.com/useriscoolb/taurus-3>), from the copy its author handed over on
2026-12-06 with the license below, each adapted to SPMod (names shown, keys, defaults, where it is opened from):

- Game Mode (`tweak/Sources/Shared/GameMode/`), the player's title colour (`Shared/PlayerTitleColor/`) and the
  particle themes (`Shared/Themes3D/SGTheme3DOverlay.*`, `SGThemes3DPage.*`);
- Flashlight Sync (`Shared/FlashlightSync/`) and the TV / AirPlay and CarPlay pages (`Shared/AirPlay/`), with
  their lines in `Shared/Player/VideoSwitch.x` and `Shared/LiveActivity/LiveActivity.x`;
- the animated playlist cover (`Redesigned/Playlist/PlaylistMotion.*` and its part of `PlaylistHeader.x`);
- the full track editor (`Shared/LocalFiles/TrackEditor.m`, cut from the fork's `EditInfoMenu.x`);
- NOVA (`Shared/NOVA/`), and the recipe `scripts/build-nova.sh` follows to build its engine. That license says of itself that it covers only
contributions whose copyright holder authorizes it; nothing else of that project is used.

> MIT License
>
> Copyright (c) 2026 the respective copyright holders of the original contributions licensed under MIT
>
> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
> documentation files (the "Software"), to deal in the Software without restriction, including without limitation
> the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and
> to permit persons to whom the Software is furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all copies or substantial portions
> of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO
> THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
> AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF
> CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS
> IN THE SOFTWARE.
>
> Scope: This license applies only to original contributions for which the copyright holder authorizes MIT
> licensing. Existing third-party licenses and copyright notices remain applicable.

## llama.cpp

NOVA's engine is llama.cpp (<https://github.com/ggml-org/llama.cpp>), MIT License, Copyright (c) 2023-2026 The
ggml authors. It is not in this repository: `scripts/build-nova.sh` fetches the pinned commit and builds it
into `vendor/nova/`, and the tweak links it. The model NOVA runs (LiquidAI LFM2.5-1.2B-Instruct, GGUF) is not
shipped either; the app downloads it from huggingface.co when asked, under Liquid AI's own license.
