# KyouNime

KyouNime is a Flutter application for discovering and watching anime, as well as reading manga from multiple online sources.

The project explores an **embedded JavaScript plugin system** that allows anime and manga sources to be implemented, loaded, and managed independently from the core Flutter application.

> [!NOTE]
> KyouNime is currently under development. The JavaScript embedding approach, plugin system, architecture, UI, and project structure are experimental and may change as development progresses.

## Goals

- Experiment with running JavaScript directly within the Flutter application.
- Explore a modular system for implementing and integrating anime and manga sources using JavaScript plugins.
- Support multiple anime and manga sources.
- Build a clean, readable, and extensible codebase.
- Make it easy to add new sources and features.

## Experimental Plugin System

KyouNime aims to explore using JavaScript as an extension layer for source integrations.

The intended direction is to separate the application into two main parts:

- **Flutter Core** — Handles the user interface, application state, navigation, and native functionality.
- **JavaScript Plugins** — Encapsulate source-specific logic for discovering anime, retrieving episodes, searching manga, and accessing chapter information.

This approach is intended to make source integrations more modular and easier to extend without requiring every source implementation to be built directly into the Flutter codebase.

The plugin API, JavaScript runtime, loading mechanism, and communication between Flutter and JavaScript are still experimental and subject to change.

## Project Status

KyouNime is a work in progress. Current development focuses on exploring the architecture and feasibility of JavaScript embedding and a modular plugin system before establishing stable APIs and long-term compatibility guarantees.

## License

Licensed under the MIT License. See [LICENSE](https://github.com/arsa0x/kyounime/blob/main/LICENSE) for more information.
