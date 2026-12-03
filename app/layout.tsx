import type { Metadata } from 'next'
import './globals.css'

export const metadata: Metadata = { title: 'Saloob POS', description: 'Restaurant operations for Saloob Filipino Kitchen & Table' }
export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) { return <html lang="en"><body>{children}</body></html> }
