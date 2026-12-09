const YOUTUBE_HOSTS = [
  'youtube.com',
  'www.youtube.com',
  'm.youtube.com',
  'youtube-nocookie.com',
  'www.youtube-nocookie.com',
]
const VIMEO_HOSTS = ['vimeo.com', 'www.vimeo.com', 'player.vimeo.com']
const YOUTUBE_ID = /^[\w-]{6,20}$/
// Related videos only from the same channel, no annotations, and inline on iPhones.
const YOUTUBE_PARAMS = 'rel=0&playsinline=1&iv_load_policy=3'

export type Video = { provider: 'YouTube' | 'Vimeo'; src: string; youtubeId: string | null }

export function video(url: string): Video | null {
  let parsed: URL
  try {
    parsed = new URL(url)
  } catch {
    return null
  }
  if (parsed.protocol !== 'https:') return null

  const host = parsed.hostname
  const parts = parsed.pathname.split('/').filter(Boolean)

  let id: string | null | undefined = null
  if (host === 'youtu.be') id = parts[0]
  else if (YOUTUBE_HOSTS.includes(host)) {
    id =
      parts[0] === 'watch'
        ? parsed.searchParams.get('v')
        : ['embed', 'shorts', 'live'].includes(parts[0] ?? '')
          ? parts[1]
          : null
  } else if (VIMEO_HOSTS.includes(host)) {
    const vimeo = parts.find((part) => /^\d+$/.test(part))
    return vimeo ? { provider: 'Vimeo', src: `https://player.vimeo.com/video/${vimeo}?dnt=1`, youtubeId: null } : null
  } else return null

  if (!id || !YOUTUBE_ID.test(id)) return null
  return { provider: 'YouTube', src: `https://www.youtube-nocookie.com/embed/${id}?${YOUTUBE_PARAMS}`, youtubeId: id }
}

export function youtubeThumbnail(id: string) {
  return `https://i.ytimg.com/vi/${id}/hqdefault.jpg`
}

export function isLinkable(url: string) {
  return /^https?:\/\//i.test(url) || (url.startsWith('/') && !url.startsWith('//'))
}
