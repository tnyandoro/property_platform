import type { ChangeEvent } from 'react'

type PhotoPickerProps = {
  onSelect: (file: File) => void
  disabled?: boolean
}

export function PhotoPicker({ onSelect, disabled = false }: PhotoPickerProps) {
  function handleChange(event: ChangeEvent<HTMLInputElement>) {
    const file = event.currentTarget.files?.[0]
    if (file) onSelect(file)
    event.currentTarget.value = ''
  }

  return (
    <div className="photo-picker">
      <label className="photo-picker-button">
        <span>Take photo</span>
        <input
          type="file"
          accept="image/jpeg,image/png,image/webp"
          capture="environment"
          disabled={disabled}
          onChange={handleChange}
        />
      </label>
      <label className="photo-picker-button">
        <span>Choose image</span>
        <input
          type="file"
          accept="image/jpeg,image/png,image/webp"
          disabled={disabled}
          onChange={handleChange}
        />
      </label>
    </div>
  )
}
