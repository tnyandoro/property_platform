import { describe, expect, it } from 'vitest'
import { PRICING_PLANS, TRIAL_DAYS, formatPlanPrice } from './plans'

describe('PropaKeep pricing plans', () => {
  it('defines the agreed 45-day trial', () => {
    expect(TRIAL_DAYS).toBe(45)
  })

  it('sets monthly and annual prices with two months free', () => {
    expect(PRICING_PLANS.map((plan) => [plan.monthlyPrice, plan.annualPrice])).toEqual([
      [5, 50],
      [15, 150],
      [35, 350],
      [null, null],
    ])
  })

  it('defines the agreed active-unit limits', () => {
    expect(PRICING_PLANS.map((plan) => plan.unitLimit)).toEqual([5, 30, 100, null])
  })

  it('formats monthly, annual and custom prices', () => {
    expect(formatPlanPrice(PRICING_PLANS[0], 'monthly')).toBe('$5')
    expect(formatPlanPrice(PRICING_PLANS[0], 'annual')).toBe('$50')
    expect(formatPlanPrice(PRICING_PLANS[3], 'monthly')).toBe('Custom')
  })
})
