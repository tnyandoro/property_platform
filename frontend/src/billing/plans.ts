export type BillingCycle = 'monthly' | 'annual'

export type PricingPlan = {
  id: 'starter' | 'growth' | 'professional' | 'enterprise'
  name: string
  audience: string
  description: string
  monthlyPrice: number | null
  annualPrice: number | null
  unitLimit: number | null
  staffLimit: number | null
  features: string[]
  highlighted?: boolean
}

export const TRIAL_DAYS = 45

export const PRICING_PLANS: PricingPlan[] = [
  {
    id: 'starter',
    name: 'Starter',
    audience: 'For individual landlords',
    description: 'The essentials for keeping a small rental portfolio organised.',
    monthlyPrice: 5,
    annualPrice: 50,
    unitLimit: 5,
    staffLimit: 1,
    features: [
      'Property, unit and tenant records',
      'Lease records and document storage',
      'Rent and payment tracking',
      'Maintenance requests',
      'Tenant portal',
      'Portfolio dashboard',
    ],
  },
  {
    id: 'growth',
    name: 'Growth',
    audience: 'For growing landlords and small agencies',
    description: 'More visibility and control as your property portfolio expands.',
    monthlyPrice: 15,
    annualPrice: 150,
    unitLimit: 30,
    staffLimit: 5,
    highlighted: true,
    features: [
      'Everything in Starter',
      'Property inspections and photo evidence',
      'Lease renewal and extension workflows',
      'Tenant notifications',
      'Document publishing and sharing',
      'Detailed operational reports',
      'Up to 5 staff accounts',
    ],
  },
  {
    id: 'professional',
    name: 'Professional',
    audience: 'For established property managers',
    description: 'Advanced oversight for larger, multi-person property operations.',
    monthlyPrice: 35,
    annualPrice: 350,
    unitLimit: 100,
    staffLimit: null,
    features: [
      'Everything in Growth',
      'Multiple staff accounts',
      'Role-based access',
      'Portfolio-wide reporting',
      'Advanced operational oversight',
      'Priority support',
      'Data export',
    ],
  },
  {
    id: 'enterprise',
    name: 'Enterprise',
    audience: 'For larger agencies and portfolios',
    description: 'A tailored setup for complex property management operations.',
    monthlyPrice: null,
    annualPrice: null,
    unitLimit: null,
    staffLimit: null,
    features: [
      'Everything in Professional',
      '100+ managed units',
      'Custom onboarding and migration',
      'Dedicated support',
      'Custom integrations',
      'Tailored access and reporting',
    ],
  },
]

export function formatPlanPrice(plan: PricingPlan, cycle: BillingCycle): string {
  const amount = cycle === 'annual' ? plan.annualPrice : plan.monthlyPrice
  return amount === null ? 'Custom' : `$${amount}`
}
