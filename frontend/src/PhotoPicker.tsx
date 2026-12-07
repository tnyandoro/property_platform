import type { ChangeEvent } from 'react'

type PhotoPickerProps = {
  onSelect: (file: File) => void
  disabled?: boolean
  multiple?: boolean
}

export function PhotoPicker({ onSelect, disabled = false, multiple = false }: PhotoPickerProps) {
  function handleChange(event: ChangeEvent<HTMLInputElement>) {
    const files = Array.from(event.currentTarget.files ?? [])
    files.forEach(onSelect)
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
          multiple={multiple}
          disabled={disabled}
          onChange={handleChange}
        />
      </label>
    </div>
  )
}
