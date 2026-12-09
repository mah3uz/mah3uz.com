<script setup lang="ts">
// A video shows its poster in the theme's frame until it's asked for: the player, and everything it loads from
// YouTube or Vimeo, arrives only with the click, and then starts by itself.
import { computed, ref } from 'vue'
import { Image } from '@nibble'
import type { AssetValue } from '@site/types'
import Corners from '../../components/Corners.vue'
import Peel, { peelCut } from '../../components/Peel.vue'
import { isLinkable, video, youtubeThumbnail } from '../../lib/embed'

const props = defineProps<{
  url: string
  caption?: string | null
  poster?: AssetValue | null
  length?: string | null
}>()

const PEEL = 104
const found = computed(() => video(props.url))
const thumbnail = computed(() => (found.value?.youtubeId ? youtubeThumbnail(found.value.youtubeId) : null))
const hasPoster = computed(() => Boolean(props.poster || thumbnail.value))
const playing = ref(false)
const src = computed(() => {
  const source = found.value?.src
  if (!source || !playing.value) return source
  return `${source}${source.includes('?') ? '&' : '?'}autoplay=1`
})
const label = computed(() => props.caption || 'the video')
</script>

<template>
  <figure v-if="found" class="not-prose my-10">
    <div class="group relative">
      <div
        class="bg-surface relative aspect-video overflow-hidden rounded-[1.75rem]"
        :class="{ 'neat-peeled': hasPoster && !playing }"
        :style="hasPoster && !playing ? { '--peel-cut': peelCut(PEEL) } : undefined"
      >
        <button
          v-if="hasPoster && !playing"
          type="button"
          class="absolute inset-0 block size-full cursor-pointer focus-visible:outline-offset-[-6px]"
          :aria-label="`Play ${label}, from ${found.provider}`"
          @click="playing = true"
        >
          <Image
            v-if="poster"
            :image="poster"
            sizes="(min-width: 768px) 68ch, 100vw"
            class="size-full object-cover transition-transform duration-700 ease-[cubic-bezier(0.16,1,0.3,1)] group-hover:scale-[1.03]"
          />
          <img
            v-else-if="thumbnail"
            :src="thumbnail"
            alt=""
            loading="lazy"
            class="size-full object-cover transition-transform duration-700 ease-[cubic-bezier(0.16,1,0.3,1)] group-hover:scale-[1.03]"
          />
          <span class="bg-ink/10 group-hover:bg-ink/0 absolute inset-0 transition-colors duration-500" />
          <span
            class="text-accent-ink absolute top-1/2 left-1/2 grid size-20 -translate-1/2 place-items-center rounded-full bg-accent shadow-[0_18px_40px_-12px_color-mix(in_oklab,var(--neat-accent)_90%,transparent)] ring-8 ring-accent/25 transition-transform duration-500 ease-[cubic-bezier(0.16,1,0.3,1)] group-hover:scale-110"
            aria-hidden="true"
          >
            <svg viewBox="0 0 24 24" class="ml-1 size-8" fill="currentColor"><path d="M7 4.5v15l13-7.5z" /></svg>
          </span>
        </button>
        <iframe
          v-else
          :src="src ?? undefined"
          :title="caption || 'Embedded video'"
          :loading="playing ? 'eager' : 'lazy'"
          referrerpolicy="strict-origin-when-cross-origin"
          sandbox="allow-scripts allow-same-origin allow-presentation allow-popups"
          allow="autoplay; fullscreen; picture-in-picture"
          class="size-full"
        ></iframe>
        <Corners v-if="hasPoster && !playing" inset="1.25rem" />
      </div>
      <Peel v-if="hasPoster && !playing" :size="PEEL" />
    </div>
    <figcaption class="mt-4 flex flex-wrap items-baseline gap-x-2 gap-y-1 text-sm text-muted">
      <span v-if="caption">{{ caption }}</span>
      <span class="text-faint font-mono text-xs">
        <template v-if="length">{{ length }} · </template>plays from {{ found.provider }}
      </span>
    </figcaption>
  </figure>
  <a v-else-if="isLinkable(url)" :href="url" rel="noopener noreferrer">{{ caption || url }}</a>
</template>
