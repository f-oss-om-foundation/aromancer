# [aromancer(rubygems)](https://rubygems.org/gems/aromancer)
# [aromancer(github)](https://github.com/f-oss-om-foundation/aromancer)
## word
### sentence
#### scroll
#### chapter
##### dictionary
##### story
###### legend
###### [aromancer_serve](https://github.com/f-oss-om-foundation/aromancer_serve)

##### __current version:__
[![Gem Version](https://badge.fury.io/rb/aromancer.svg)](https://badge.fury.io/rb/aromancer)


```json
{
  "tldr": "aromancer is a unix tarot card game.",
  "v0.1.1": [
    "serverless gameplay",
    "runs in local user memory only",
    "removes aromancer_serve dependency"
  ]
}
```

### `aromancer_serve` gameplay
> `aromancer_serve` is built such that it can be hosted
> over http. the simplest implementation of this is to
> run `aromancer_serve` locally and then run the gem on the same system.
```bash
gem install aromancer && aromancer serve
```
> then, from different terminal run
```bash
aromancer
```
#### `in-game`
> go to `configure` to modify `aromancer_serve` connection details

### `serverless` gameplay
> note: running serverless gameplay will overwrite
> any existing game data and user configuration.
```bash
aromancer serverless
```

![aromancer screenshot](./screenshot.png)

[rubygems](https://rubygems.org/gems/aromancer)
[license](http://opensource.org/licenses/MIT)
[issues](https://github.com/f-oss-om-foundation/aromancer/issues)

#### aromancer by scot reichman is copyright (2026)
