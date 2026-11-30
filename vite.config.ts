import { defineConfig } from 'vite'
import chapters from './src/chapters.json' with { type: 'json' }

export default defineConfig({
  plugins: [{
    name: 'journey-chapters',
    transformIndexHtml(html) {
      const links = chapters.map((chapter, index) => {
        const number = String(index).padStart(2, '0')
        return `<a href="#${chapter.id}" aria-label="${number} — ${chapter.title}" title="${chapter.title}">${number}</a>`
      }).join('')
      const sections = chapters.map((chapter, index) => {
        const number = String(index).padStart(2, '0')
        const title = index === 0
          ? '<span class="mask"><span>The</span></span><span class="mask"><span>Descent<span class="period">.</span></span></span>'
          : `<span class="mask"><span>${chapter.title}</span></span>`
        return `<section id="${chapter.id}" class="chapter ${chapter.side}" aria-labelledby="${chapter.id}-title" style="--at:${chapter.at}">
          <div class="copy">
            <p class="eyebrow"><span>${index === 0 ? 'An interactive mountain journey' : number + ' / ' + chapter.label}</span></p>
            <${index === 0 ? 'h1' : 'h2'} id="${chapter.id}-title" tabindex="-1">${title}</${index === 0 ? 'h1' : 'h2'}>
            <p class="description">${chapter.description}</p>
            ${index === 0 ? '<a class="action" href="#first-descent">Begin descent <span aria-hidden="true">↓</span></a>' : index === chapters.length - 1 ? '<a class="action" href="#beginning">Ride again <span aria-hidden="true">↑</span></a>' : ''}
          </div>
        </section>`
      }).join('')
      return html.replace('<!-- chapters -->', sections)
        .replace('<!-- journey navigation -->', links)
    },
  }],
})
