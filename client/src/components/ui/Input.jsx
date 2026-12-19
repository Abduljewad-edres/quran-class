import styles from './Input.module.css';

const Input = ({ label, error, id, className = '', endAdornment = null, ...props }) => (
  <div className={styles.field}>
    {label && <label htmlFor={id} className={styles.label}>{label}</label>}
    <div className={styles.inputWrap}>
      <input
        id={id}
        className={`${styles.input} ${endAdornment ? styles.withAdornment : ''} ${error ? styles.inputError : ''} ${className}`}
        {...props}
      />
      {endAdornment && <div className={styles.adornment}>{endAdornment}</div>}
    </div>
    {error && <span className={styles.error} role="alert">{error}</span>}
  </div>
);

export default Input;
