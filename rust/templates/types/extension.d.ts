/**
 * What an extension exports. Implement exactly the capabilities declared
 * in `manifest.json`: declaring one that is not exported fails the install,
 * and an exported function that is not declared is never called.
 *
 * Every function may be `async`. Throwing (or rejecting) reports an error
 * to the user; the message is shown, so make it meaningful, for example
 * `throw new Error("Site layout changed")`.
 *
 * Each call must finish in 30 seconds (JavaScript that never yields is
 * interrupted sooner) and may return at most 8 MiB of JSON.
 */

import type { Page, ContentSummary, ContentDetails, Episode, MediaSource } from "./kyounime";

export interface Extension {
  /** Currently airing anime / recently updated manga. */
  ongoing?(args: PageArgs): Awaitable<Page<ContentSummary>>;
  trending?(args: PageArgs): Awaitable<Page<ContentSummary>>;
  search?(args: SearchArgs): Awaitable<Page<ContentSummary>>;
  details?(args: ContentArgs): Awaitable<ContentDetails>;
  /** Episodes (anime) or chapters (manga) of one title. */
  episodes?(args: ContentArgs): Awaitable<Episode[]>;
  /** Streams (anime) or page images (manga) of one episode. */
  media?(args: SourcesArgs): Awaitable<MediaSource[]>;
}

interface PageArgs {
  /** Starts at 1. */
  page: number;
}

interface SearchArgs extends PageArgs {
  query: string;
}

/** For `details` and `episodes`: the `id` of a `ContentSummary`. */
interface ContentArgs {
  id: string;
}

interface SourcesArgs {
  /** The `id` of the `ContentSummary` the episode belongs to. */
  content_id: string;
  /** The `id` of the `Episode`. */
  episode_id: string;
}

export type Awaitable<T> = T | Promise<T>;
