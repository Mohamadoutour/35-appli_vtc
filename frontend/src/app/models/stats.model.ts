export interface Stats {
  session_mileage: {
    session_id: string;
    mileage: number;
    start_time: string;
  }[];
  monthly_mileage: number;
  yearly_mileage: number;
  start_date: string | null;
  yearly_mileage_breakdown: { [key: number]: number };
}
