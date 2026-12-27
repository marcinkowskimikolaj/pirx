# Voice

[Po polsku](../przewodniki/glos.md)

## Speak instead of typing

1. Settings › **Voice**: download a model.

   | Model | Size | Good for |
   |---|---|---|
   | Parakeet v3 | 470 MB | everyday use, the fastest, 25 languages |
   | Whisper large-v3 turbo | 600 MB | the most accurate in Polish |
   | Whisper small | 216 MB | when space is short; makes more mistakes |

2. Under **Try it**, say a sentence and see what the model hears.
3. In any app hold **⌥ Space** and speak.
4. Let go. Pirx writes down the sentence and starts at once.

To read the text first and press Enter yourself, turn off **Starts at once**.

Your speech is transcribed on this Mac and does not leave it.

**Already use a dictation app?** Choose it under **Dictation apps**. Pirx knows Wispr Flow and the Claude app; **Add** takes another one that types at the cursor. Pirx opens the field and the app types the text.

## Words it hears wrong

Dictation often gets names wrong. Under **Voice › Words heard wrong** write one in a line, what is heard and what it should be, for example `clod = Claude`. Pirx puts it right in every request.

## Hear the answers

Turn on **Reads answers aloud**. Pirx uses the voices of macOS, without the internet, and picks the best one installed for the language of the answer. You can download better voices in System Settings › Accessibility.

With **Listens after its own question** Pirx turns on the microphone after it has read a question to you, and stops when you go quiet. This needs a speech model on this Mac, not a dictation app.

A new request, the shortcut or Esc stops the reading.
