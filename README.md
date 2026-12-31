# Medio - A Free MacOS Diff Checker

> New: [**Muestro**](https://github.com/nuance-dev/muestro) opens any file, on Mac, Windows, Linux and in the [browser](https://nuance-dev.github.io/muestro/desk/). Free and open source.

![image](https://github.com/user-attachments/assets/bf2e4860-d209-4c17-b74b-592dec01ed5e)

A fast, native and free macOS text comparison tool with real-time diff highlighting and a minimal interface.

Because the world really needed another diff checker.

## Features

- **Real-time Comparison**: See differences instantly as you type
- **Smart Diff Detection**: Intelligent word-level difference highlighting
- **Auto, Dark and Light modes**: Seamlessly adapts to your system theme with a trinary switcher and appearance-aware icon
- **Native Performance**: Built with SwiftUI and AppKit for optimal performance

![42115](https://github.com/user-attachments/assets/d4a202c5-a160-4a66-a7c7-dad346de86a3)

UPDATE: from v3.0.0 onwards Medio is using the [Differ](https://github.com/tonyarnold/Differ) Swift package

## Comparing text

Start typing in Original, or paste two versions from the clipboard. The **Paste** button becomes **Replace** when the pane has text. It replaces the whole pane. Standard ⌘V edits the selection as usual.

| Action | Shortcut |
| --- | --- |
| Focus Original or Revised | ⌘1 or ⌘2 |
| Paste as Original or Revised | ⇧⌘1 or ⇧⌘2 |
| Next or previous change | ⌘G or ⇧⌘G |
| Swap sides | ⇧⌘S |
| New comparison window | ⌘N |

The change count opens a list of changed line ranges. Click a mark between the panes to jump directly to a change. Both editors scroll to the change without selecting text. **Link Scrolling** optionally keeps both editors at the same percentage as you scroll manually.

Each change groups consecutive edited lines. Minus and plus signs identify the affected sides. Dotted and solid underlines distinguish removed and added text. Comparisons include case, spaces, punctuation and final newlines. CRLF and LF count as the same line break. The text stays in the window, and Medio reads the clipboard only when you paste.

## 💻 Get it

You can find the .app here:
[mediano.vercel.app](https://mediano.vercel.app)

Or download from the [releases](https://github.com/nuance-dev/Medio/releases) page.

This is a designer's first Swift app so it's probably really buggy, feel free to [report](https://github.com/nuance-dev/Medio/issues) any bugs found and I'll do my best to fix them.

## 🥑 Fun facts?

- First version was made within a day by Claude Sonnet 3.5

- Medio was actually used to develop itself

![72366](https://github.com/user-attachments/assets/d31f9a8f-d76f-446b-bba7-c3ffdf29660e)


## 🤝 Contributing

We welcome contributions! Here's how you can help:

1. Clone the repository
2. Create your feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit your changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

Please ensure your PR:

- Follows the existing code style
- Includes appropriate tests
- Updates documentation as needed

## 📝 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🔗 Links

- Website: [Nuanc.me](https://nuanc.me)
- Report issues: [GitHub Issues](https://github.com/nuance-dev/Medio/issues)
- Follow updates: [@Nuanced](https://twitter.com/Nuancedev)
