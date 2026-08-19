import Hero from '../components/landing/Hero.jsx'
import Journey from '../components/landing/Journey.jsx'
import Stats from '../components/landing/Stats.jsx'
import Features from '../components/landing/Features.jsx'
import CTA from '../components/landing/CTA.jsx'
import Footer from '../components/landing/Footer.jsx'

export default function Home() {
  return (
    <main className="bg-canvas text-fg">
      <Hero />
      <Journey />
      <Stats />
      <Features />
      <CTA />
      <Footer />
    </main>
  )
}
