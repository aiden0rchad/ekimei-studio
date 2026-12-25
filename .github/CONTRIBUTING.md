# Contributing

Thanks for helping improve Ekimei Studio.

## Before opening an issue

- Search existing issues and the [user guide](https://aiden0rchad.github.io/ekimei-studio/).
- For a sign that looks wrong, name the station and line, and attach a photo of the real sign if you have one. Use a photo you took yourself, or link to one.
- Use the bug template for problems and the feature template for ideas.

## Pull requests

Keep changes focused. Say what was wrong, how you fixed it and what people will notice. Add before and after pictures for anything visible.

You need an Apple silicon Mac with macOS 15 or later and Swift 6. The app has no third-party packages, and it should stay that way.

```sh
scripts/test.sh
scripts/make_app.sh
"dist/Ekimei Studio.app/Contents/MacOS/EkimeiStudio" --self-test
```

For the user guide:

```sh
npm --prefix docs ci
npm --prefix docs run build
```

### Station data

Don't edit `stations.sqlite` or `map.json` by hand. Change the files in `data/`, then run `python3 scripts/build_db.py` or `python3 scripts/build_map.py`. The [development page](https://aiden0rchad.github.io/ekimei-studio/development) explains how they fit together.

### Words in the app

Short, plain, sentence case, British spelling, no exclamation marks.

## Licence

By contributing, you agree that your work is shared under the project's [PolyForm Noncommercial License](https://github.com/aiden0rchad/ekimei-studio/blob/main/LICENSE).
