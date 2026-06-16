import { Injectable } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Observable } from 'rxjs';
import { LocationLog } from '../models/location-log.model';

@Injectable({
  providedIn: 'root'
})
export class ApiService {
  private apiUrl = 'http://127.0.0.1:5002';

  constructor(private http: HttpClient) { }

  getLocations(): Observable<LocationLog[]> {
    return this.http.get<LocationLog[]>(`${this.apiUrl}/locations`);
  }

  syncData(data: LocationLog[]): Observable<any> {
    return this.http.post(`${this.apiUrl}/sync`, data);
  }

  getStats(): Observable<any> {
    return this.http.get(`${this.apiUrl}/stats`);
  }

  calculateMileage(distance: number, fiscal_power: number, is_electric: boolean, fiscal_year: number): Observable<any> {
    const body = { distance, fiscal_power, is_electric, fiscal_year };
    return this.http.post(`${this.apiUrl}/calculate-mileage`, body);
  }
}
