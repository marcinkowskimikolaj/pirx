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
| [swift-aec3](https://github.com/PycKamil/swift-aec3) 0.1.0, WebRTC's echo canceller in Swift, written after [sonora-aec3](https://github.com/dignifiedquire/sonora) | BSD-3-Clause, [below](#swift-aec3-webrtc) | Takes what the Mac plays out of the microphone |
| [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) 2.0.4, its C header | Apache-2.0 | Interface to an optional speech engine that is not part of the app |

## swift-aec3 (WebRTC)

```
Copyright (c) 2011, The WebRTC Project Authors. All rights reserved.
Copyright (c) 2016, Arun Raghavan and contributors. All rights reserved.
Copyright (c) 2026, dignifiedquire. All rights reserved.
Copyright (c) 2026, Kamil Pyć. All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are
met:

  * Redistributions of source code must retain the above copyright
    notice, this list of conditions and the following disclaimer.

  * Redistributions in binary form must reproduce the above copyright
    notice, this list of conditions and the following disclaimer in
    the documentation and/or other materials provided with the
    distribution.

  * Neither the name of Google nor the names of its contributors may
    be used to endorse or promote products derived from this software
    without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
"AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

## System components (not distributed)

- macOS frameworks: ScreenCaptureKit, ApplicationServices (AX), Speech /
  SpeechAnalyzer, AVFoundation, AppKit, Combine.
- The `say`(1) system voices (Samantha, Daniel, Sandy) used to synthesize the
  540 voice fixtures in `bench/voice/` — regenerated locally by
  `scripts/make_voice_wavs.sh`, not distributed.