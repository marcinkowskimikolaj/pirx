# Third-party notices

Pirx grew out of [Skyfall](https://github.com/PycKamil/skyfall) by Kamil Pyć (MIT). Thank you, Kamil.

## Ideas and methods

Written anew for Pirx after reading these projects. All are MIT.

| Project | What Pirx learned from it |
|---|---|
| [Freefall](https://github.com/walidboulanouar/freefall) | requests replayed without the model, instant commands, work behind the front app |
| [yabai](https://github.com/koekeishiya/yabai) (Åsmund Vikane) | telling a window that it has the keyboard without raising it |
| [Hush](https://github.com/OgnjenAdzic28/hush) (Ognjen Adzic), [FreeSky](https://github.com/xdlkc/freesky) (Evan Zhang), [Trope CUA](https://github.com/tropeai/trope-cua) (Victor Vannara) | what Safari and Chrome need to take events in the background |
| [OpenSkydive](https://github.com/Mars-CRM-Agent/OpenSkydive) | giving the front back when an app takes it |
| [OpenComputerUse](https://github.com/IAmJSD/OpenComputerUse) (Astrid Gealer) | answering the window for choosing a file while the app stays behind |
| [OpenClicky](https://github.com/prasanthsasikumar/openclicky) (Prasanth Sasikumar), [TipTour](https://github.com/milind-soni/tiptour-macos) (Milind Soni) | guides that go on when the person has clicked |

## The model on this Mac

| What | License | Use |
|---|---|---|
| [Gemma 4 E2B Skyfall](https://huggingface.co/KamilPyc/gemma-4-E2B-skyfall-coreai) by Kamil Pyć, tuned from Google's Gemma 4 E2B; downloaded by the person | Apache-2.0 | Pirx's own model: plans steps on the Neural Engine |
| [LiteRT-LM](https://github.com/google-ai-edge/LiteRT-LM) 0.21.0 nightly and its Apple Core AI support (Google) | Apache-2.0 | Runs that model; two libraries inside the app |

The model, the engine around it and the way it is asked come from Skyfall. Pirx would have no model of its own without Kamil's work.

## Speech, type and icons

| What | License | Use |
|---|---|---|
| [FluidAudio](https://github.com/FluidInference/FluidAudio) 0.18.8 | Apache-2.0 | Parakeet on the Neural Engine |
| [WhisperKit / argmax-oss-swift](https://github.com/argmaxinc/argmax-oss-swift) 1.2.0 | MIT | Whisper on the Neural Engine |
| Parakeet TDT 0.6B v3 (NVIDIA), downloaded by the person | CC-BY-4.0 | Speech to text |
| Whisper large-v3 turbo and small (OpenAI), downloaded by the person | MIT | Speech to text |
| [DM Sans](https://github.com/googlefonts/dm-fonts), [DM Mono](https://github.com/googlefonts/dm-mono) | OFL-1.1 | The settings window |
| [Lucide](https://lucide.dev) icons | ISC | The settings window |
| [LobeHub icons](https://github.com/lobehub/lobe-icons) | MIT | Logos of tools; the trademarks belong to their owners |

## Libraries

| Library | License | Use |
|---|---|---|

## System components (not distributed)

- macOS frameworks: ScreenCaptureKit, ApplicationServices (AX), Speech /
  SpeechAnalyzer, AVFoundation, AppKit, Combine.
- The `say`(1) system voices (Samantha, Daniel, Sandy) used to synthesize the
  540 voice fixtures in `bench/voice/` — regenerated locally by
  `scripts/make_voice_wavs.sh`, not distributed.