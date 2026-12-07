import { describe, expect, it } from 'vitest';
import { isDarkishTheme } from '../src/utils/theme';

const darkThemes = [
  'dark',
  'halloween',
  'forest',
  'black',
  'luxury',
  'dracula',
];
const lightThemes = ['light', 'cupcake', 'procyon'];

describe('dark theme classification', () => {
  it.each(darkThemes)('recognizes %s as a dark theme', (theme) => {
    expect(isDarkishTheme(theme)).toBe(true);
  });

  it.each(lightThemes)('recognizes %s as a non-dark theme', (theme) => {
    expect(isDarkishTheme(theme)).toBe(false);
  });
});
