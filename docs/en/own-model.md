# A model on this Mac and your own model

[Po polsku](../przewodniki/wlasny-model.md)

## Pirx's model

No account, no key and no other app. It needs macOS 27 and about 5 GB of disk space.

1. Settings › **Brain** › Pirx's model: click the download button, 3.2 GB. If you cancel, the next download goes on from where it stopped.
2. Once downloaded, it is in use. The first time it takes longer to load.

To free the space, choose another model and click the bin next to Pirx's model.

It is [Gemma 4 E2B](https://huggingface.co/KamilPyc/gemma-4-E2B-skyfall-coreai) tuned for using a computer. Kamil Pyć made it for the [Skyfall](https://github.com/PycKamil/skyfall) project and shared it under Apache 2.0. Many thanks!

It is good for simple requests: click, type, tick, scroll, find. Longer tasks across several apps are better left to Claude or Codex. The request and the text of the window do not leave this Mac.

## Your own model

Pirx can also ask any model behind an address compatible with the OpenAI API (`/chat/completions`).

**The model must support tool calling.** Without it, it answers but clicks nothing.

### Ollama on this Mac

1. Install [Ollama](https://ollama.com/download) and download a model that supports tools, for example `ollama pull qwen3:14b`.
2. Settings › **Brain** › Your own model › **Set up**.
3. Choose **Ollama**. Pirx finds the models you have.
4. Click **Choose** and pick one. Leave the key empty.
5. Click **Check**.

Below the address you will see: "The text of the window does not leave this Mac".

Pirx talks to Ollama on this Mac in Ollama's own way and asks for a memory of 16 thousand tokens. The default can be too short for the tools and the text of a window, and the model then loses the beginning of the request. There is nothing for you to set. In LM Studio you set the context length when you load a model: choose at least 16 thousand.

### A provider with a key

1. Choose **OpenRouter** or **Other** and enter the address. **Load list** shows the models available.
2. Paste the key and click **Save**. It goes to Pirx's encrypted keychain, not to the settings.
3. Click **Check**.

You pay the provider for these questions. One request usually takes several, each with the text of the window.

## Limits of your own model

- The address must start with `https://` unless it points to this Mac. Redirects are refused, so that the key cannot end up elsewhere.
- Searching the internet and add-ons do not work.
- A model that takes no pictures works from the text of the window alone.
