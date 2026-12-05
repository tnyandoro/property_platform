import type { ChangeEvent } from 'react'

type PhotoPickerProps = {
  onSelect: (file: File) => void
  disabled?: boolean
  compact?: boolean
}

export function PhotoPicker({ onSelect, disabled = false, compact = false }: PhotoPickerProps) {
  function handleChange(event: ChangeEvent<HTMLInputElement>) {
    const file = event.currentTarget.files?.[0]
    if (file) onSelect(file)
    event.currentTarget.value = ''
  }

  return (
    <div className={`photo-picker${compact ? ' photo-picker-compact' : ''}`}>
      <label className="photo-picker-button">
        <span>Take photo</span>
        <input type="file" accept="image/*" capture="environment" disabled={disabled} onChange={handleChange} />
      </label>
      <label className="photo-picker-button">
        <span>Choose image</span>
        <input type="file" accept="image/*" disabled={disabled} onChange={handleChange} />
      </label>
    </div>
  )
}
