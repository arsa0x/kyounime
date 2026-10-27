# KyouNime

KyouNime is a Flutter application for discovering and watching anime, as well as reading manga from multiple online sources.

The project aims to provide a simple user experience while maintaining a clean, modular, and extensible codebase.

> [!NOTE]
> KyouNime is currently under development. Features, UI, architecture, and project structure may change as development progresses.

## Goals

- Support multiple anime and manga sources.
- Keep source-specific implementations separate and modular.
- Maintain a clean, readable, and extensible codebase.
- Make it easy to add new sources and features.

## Sources Compatibility

KyouNime is designed to support multiple content sources, each with different capabilities and feature support.

## Anime

The following table describes the contracts currently supported by each anime source.

|  Source   | Search | Ongoing | Completed | Trending | Detail | Stream | Download |
| :-------: | :----: | :-----: | :-------: | :------: | :----: | :----: | :------: |
| Otakudesu |   ✅   |   ✅    |    ✅     |    ❌    |   ✅   |        |          |
|  Animein  |   ✅   |   ✅    |           |    ✅    |   ✅   |        |          |
| Alqanime  |        |   ✅    |           |          |        |        |          |
| Mynimeku  |        |   ✅    |           |          |        |        |          |
|  Nekopoi  |        |   ✅    |           |          |        |        |          |

## License

Licensed under the MIT License. See [LICENSE](https://github.com/arsa0x/kyounime/blob/main/LICENSE) for more information.
