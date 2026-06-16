import { Component, OnInit } from '@angular/core';
import { CommonModule } from '@angular/common';
import { MatTableModule } from '@angular/material/table';
import { ApiService } from '../../services/api.service';
import { LocationLog } from '../../models/location-log.model';
import { HttpClient, HttpClientModule } from '@angular/common/http';
import * as Papa from 'papaparse';
import { MatButtonModule } from '@angular/material/button';

@Component({
  selector: 'app-location-table',
  standalone: true,
  imports  : [CommonModule, MatTableModule, HttpClientModule, MatButtonModule],
  templateUrl: './location-table.component.html',
  styleUrl: './location-table.component.css'
})
export class LocationTableComponent implements OnInit {
  displayedColumns: string[] = ['ID', 'Timestamp', 'Latitude', 'Longitude', 'Adresse', 'Kilométrage', 'Type Log', 'Session ID', 'Course ID', 'Est Synchronisé'];
  dataSource: LocationLog[] = [];

  constructor(private apiService: ApiService, private http: HttpClient) { }

  ngOnInit(): void {
    this.loadLocations();
  }

  loadLocations() {
    this.apiService.getLocations().subscribe(data => {
      this.dataSource = data;
    });
  }

  syncData() {
    console.log('Sync data button clicked');
    this.http.get('assets/vtc_export_20250824_130335.csv', { responseType: 'text' })
      .subscribe(csvData => {
        console.log('CSV data fetched');
        Papa.parse(csvData, {
          header: true,
          skipEmptyLines: true,
          complete: (result) => {
            console.log('CSV data parsed', result.data);
            const locationLogs: LocationLog[] = result.data as LocationLog[];
            this.apiService.syncData(locationLogs).subscribe(response => {
              console.log('Sync successful', response);
              // Refresh the table data after successful sync
              this.loadLocations(); 
            });
          }
        });
      });
  }
}
