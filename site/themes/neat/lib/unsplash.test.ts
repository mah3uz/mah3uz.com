import { describe, expect, it } from 'vitest'
import { photoAlt, photoTitle } from './unsplash'

const caption = 'a teddy bear on a stick in front of a row of seats'

describe('photoTitle', () => {
  it("prefers my title over Unsplash's machine caption, which can be wrong", () => {
    expect(photoTitle({ title: 'Bear on the keys', alt: caption })).toBe('Bear on the keys')
  })

  it("falls back to Unsplash's caption, then the place, before calling a photo untitled", () => {
    expect(photoTitle({ alt: caption }, { location: 'Khulna, Bangladesh' })).toBe(caption)
    expect(photoTitle({}, { location: 'Khulna, Bangladesh' })).toBe('Khulna, Bangladesh')
    expect(photoTitle({})).toBeNull()
  })
})

describe('photoAlt', () => {
  it("describes the photo in my words first, so a wrong machine caption doesn't reach a screen reader", () => {
    expect(photoAlt({ title: 'Bear on the keys', description: 'A bear keyring over a keyboard.', alt: caption })).toBe(
      'A bear keyring over a keyboard.',
    )
    expect(photoAlt({ title: 'Bear on the keys', alt: caption })).toBe('Bear on the keys')
    expect(photoAlt({ alt: caption })).toBe(caption)
  })
})
