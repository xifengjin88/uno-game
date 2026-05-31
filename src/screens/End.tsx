type Props = {
  onExit: () => void;
};

export default function End({ onExit }: Props) {
  return (
    <div style={{ padding: 40, textAlign: "center" }}>
      <h2 style={{ marginBottom: 12 }}>Game Over</h2>
      <p style={{ marginBottom: 16, color: "var(--color-text-secondary)" }}>
        Thanks for playing
      </p>
      <button onClick={onExit}>Back to home</button>
    </div>
  );
}
